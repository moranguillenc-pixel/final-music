import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_item.dart';
import 'cloud_sync_service.dart';
import 'database_service.dart';
import 'lyrics_service.dart';
import 'media_session_handler.dart';
import 'settings_controller.dart';
import 'youtube_service.dart';

enum SortMode { newest, oldest, az, za, shuffled }

extension SortModeLabel on SortMode {
  String get label => switch (this) {
        SortMode.newest => 'Más recientes',
        SortMode.oldest => 'Más antiguos',
        SortMode.az => 'A → Z',
        SortMode.za => 'Z → A',
        SortMode.shuffled => 'Aleatorio visible',
      };
}

class EqPreset {
  final String name;
  final List<double> gains; // 10 bands: 31Hz .. 16kHz in dB (-12 to +12)

  const EqPreset(this.name, this.gains);
}

const List<EqPreset> defaultEqPresets = [
  EqPreset('Flat', [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
  EqPreset('Bass Boost', [6, 5, 3, 1, 0, 0, 1, 2, 2, 2]),
  EqPreset('Vocal Clarity', [-2, -1, 0, 2, 4, 5, 4, 2, 1, 0]),
  EqPreset('Rock / Anime', [4, 3, 1, -1, 0, 2, 4, 5, 4, 3]),
];

class AudioController extends ChangeNotifier {
  final DatabaseService db;
  final YoutubeService yt;
  final LyricsService lyricsService;
  final SettingsController settings;
  final CarlitosAudioHandler? mediaHandler;
  final CloudSyncService cloudSync = CloudSyncService();
  late final Player player;

  List<TrackItem> allTracks = [];
  List<TrackItem> displayTracks = [];
  List<TrackItem> queue = [];
  SortMode sortMode = SortMode.oldest;
  int currentIndex = -1;
  String? lastError;

  bool isLoadingLibrary = true;
  bool isSyncing = false;
  bool isBuffering = false;
  bool isPlaying = false;
  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);
  Duration get position => positionNotifier.value;
  Duration duration = Duration.zero;
  String activeCodec = 'OPUS';

  // Audio processing
  bool normalizeLoudness = true;
  bool eqEnabled = false;
  String activePreset = 'Flat';
  List<double> eqGains = List.filled(10, 0.0);

  // Lyrics
  List<LyricLine> lyrics = [];
  bool isLoadingLyrics = false;
  bool showSpanishTranslation = false;
  bool isTranslatingLyrics = false;

  // Offline download progress
  final Set<String> downloadingIds = {};

  // Wrapped listening tracker + Cloud Handoff
  Timer? _listenTimer;
  Timer? _syncPollTimer;
  int _sessionListenedSeconds = 0;
  TrackItem? _sessionTrack;
  RemotePlaybackState? remoteHandoff;
  String? _dismissedHandoffKey;
  int _pendingRestorePosMs = 0;
  bool _hasOpenedCurrent = false;
  String? _retriedVideoId;
  Duration _lastKnownPos = Duration.zero;
  bool _isRecoveringEof = false;
  bool _restoredLocalQueue = false;
  double _currentLoudnessDb = 0.0;
  bool _lavfiAlimiterSupported = true;

  final List<StreamSubscription<dynamic>> _subs = [];

  AudioController({
    required this.db,
    required this.yt,
    required this.lyricsService,
    required this.settings,
    this.mediaHandler,
  }) {
    player = Player(
      configuration: const PlayerConfiguration(
        osc: false,
        title: 'The Final Music',
      ),
    );
    _bindPlayerStreams();
    _bindMediaHandler();
    _startListenTracker();
  }

  void _startListenTracker() {
    _listenTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isPlaying && currentTrack != null) {
        _sessionTrack = currentTrack;
        _sessionListenedSeconds += 1;
        if (_sessionListenedSeconds % 5 == 0) {
          unawaited(_saveLocalPlaybackState());
        }
        if (_sessionListenedSeconds % 10 == 0) {
          unawaited(cloudSync.pushPlaybackState(
            track: currentTrack!,
            position: position,
            isPlaying: true,
          ));
        }
      }
    });
    _syncPollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!isPlaying) {
        unawaited(checkRemoteHandoff());
      }
    });
  }

  Future<void> _saveLocalPlaybackState() async {
    final t = currentTrack;
    if (t == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_video_id', t.videoId);
      await prefs.setInt('last_position_ms', position.inMilliseconds);
    } catch (_) {}
  }

  Future<void> _saveLocalQueueIds() async {
    if (queue.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'last_queue_ids',
        queue.map((item) => item.videoId).toList(),
      );
    } catch (_) {}
  }

  Future<void> checkRemoteHandoff() async {
    final remote = await cloudSync.fetchOtherDeviceState();
    if (remote == null || remote.videoId.isEmpty) {
      if (remoteHandoff != null) {
        remoteHandoff = null;
        notifyListeners();
      }
      return;
    }
    final key = '${remote.videoId}_${remote.updatedAt.millisecondsSinceEpoch}';
    if (key == _dismissedHandoffKey) return;
    if (currentTrack?.videoId == remote.videoId && isPlaying) return;
    final changed = remoteHandoff?.videoId != remote.videoId;
    remoteHandoff = remote;
    if (changed && !isPlaying) {
      await _pullCloudPlaylistOrder();
      final idx = queue.indexWhere((t) => t.videoId == remote.videoId);
      if (idx >= 0) {
        currentIndex = idx;
        _hasOpenedCurrent = false;
        _pendingRestorePosMs = remote.positionMs;
        positionNotifier.value = Duration(milliseconds: remote.positionMs);
      }
    }
    notifyListeners();
  }

  void dismissHandoff() {
    if (remoteHandoff != null) {
      _dismissedHandoffKey =
          '${remoteHandoff!.videoId}_${remoteHandoff!.updatedAt.millisecondsSinceEpoch}';
      remoteHandoff = null;
      notifyListeners();
    }
  }

  Future<void> resumeFromRemoteHandoff() async {
    final remote = remoteHandoff;
    if (remote == null) return;
    remoteHandoff = null;
    notifyListeners();

    // Pull latest queue/playlist order from Supabase first so "Up Next" matches 100%!
    await _pullCloudPlaylistOrder();

    final idx = displayTracks.indexWhere((t) => t.videoId == remote.videoId);
    if (idx >= 0) {
      await playFromList(displayTracks, idx);
    } else {
      final adhoc = TrackItem(
        videoId: remote.videoId,
        title: remote.title,
        artist: remote.artist,
        durationSeconds: 0,
        thumbnailUrl: remote.thumbnailUrl,
        position: 0,
      );
      queue = [adhoc, ...displayTracks];
      await playAt(0);
    }
    if (remote.positionMs > 1500) {
      await Future.delayed(const Duration(milliseconds: 500));
      await seek(Duration(milliseconds: remote.positionMs));
    }
  }

  Future<void> _flushListeningSession() async {
    final t = _sessionTrack;
    final sec = _sessionListenedSeconds;
    _sessionListenedSeconds = 0;
    _sessionTrack = null;
    if (t != null && sec >= 5) {
      await db.logListeningSession(track: t, secondsListened: sec);
    }
  }

  void _bindMediaHandler() {
    final h = mediaHandler;
    if (h == null) return;
    h.onPlay = () => player.play();
    h.onPause = () => player.pause();
    h.onNext = next;
    h.onPrevious = previous;
    h.onSeek = seek;
  }

  TrackItem? get currentTrack =>
      (currentIndex >= 0 && currentIndex < queue.length) ? queue[currentIndex] : null;

  List<TrackItem> get upNext {
    if (queue.isEmpty) return const [];
    if (currentIndex < 0) return queue;
    if (currentIndex + 1 < queue.length) {
      return queue.sublist(currentIndex + 1);
    }
    return const [];
  }

  void _bindPlayerStreams() {
    _subs.add(player.stream.playing.listen((v) {
      isPlaying = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: position,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _subs.add(player.stream.buffering.listen((v) {
      isBuffering = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: position,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _subs.add(player.stream.position.listen((v) {
      if (v > Duration.zero) _lastKnownPos = v;
      positionNotifier.value = v;
    }));
    _subs.add(player.stream.duration.listen((v) {
      duration = v;
      final t = currentTrack;
      if (t != null && v > Duration.zero) {
        mediaHandler?.syncTrack(t, v);
      }
      notifyListeners();
    }));
    _subs.add(player.stream.completed.listen((completed) {
      if (!completed) return;
      final t = currentTrack;
      final prematureEof = t != null &&
          duration > const Duration(seconds: 15) &&
          _lastKnownPos > const Duration(seconds: 3) &&
          _lastKnownPos < duration - const Duration(seconds: 4);
      if (prematureEof && !_isRecoveringEof) {
        unawaited(_recoverAtPosition(t, _lastKnownPos));
        return;
      }
      next();
    }));
    _subs.add(player.stream.log.listen((log) {
      final msg = '${log.prefix}: ${log.text}';
      if (msg.contains('alimiter') || msg.contains('dynaudnorm') || msg.contains('lavfi') || log.level == 'error') {
        debugPrint('[CARLITOS_MPV] (${log.level}) $msg');
        if ((msg.contains('alimiter') || msg.contains('lavfi')) &&
            (log.level == 'error' || msg.contains('No such filter') || msg.contains('Error'))) {
          if (_lavfiAlimiterSupported) {
            _lavfiAlimiterSupported = false;
            debugPrint('[CARLITOS_AUDIO] alimiter unavailable on this build -> clamping volume <= 100.0');
            unawaited(_applyAudioFilters());
          }
        }
      }
    }));
    _subs.add(player.stream.error.listen((err) {
      if (err.isNotEmpty) {
        final t = currentTrack;
        if (t != null && _retriedVideoId != t.videoId) {
          _retriedVideoId = t.videoId;
          unawaited(_retryWithFallback(t));
          return;
        }
        lastError = 'Audio: $err';
        isBuffering = false;
        notifyListeners();
      }
    }));
  }

  Future<void> _recoverAtPosition(TrackItem track, Duration resumeAt) async {
    _isRecoveringEof = true;
    try {
      isBuffering = true;
      lastError = null;
      notifyListeners();
      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: true,
      );
      activeCodec = stream.codec;
      _currentLoudnessDb = stream.loudnessDb;
      await player.open(Media(stream.url, httpHeaders: stream.headers), play: true);
      await _applyAudioFilters();
      if (resumeAt > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 350));
        await player.seek(resumeAt);
      }
    } catch (_) {
      // If recovery fails, advance cleanly rather than getting stuck
      await next();
    } finally {
      _isRecoveringEof = false;
    }
  }

  Future<void> _retryWithFallback(TrackItem track) async {
    final resumeAt = _lastKnownPos;
    try {
      isBuffering = true;
      lastError = null;
      notifyListeners();
      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: true,
      );
      activeCodec = stream.codec;
      _currentLoudnessDb = stream.loudnessDb;
      await player.open(Media(stream.url, httpHeaders: stream.headers), play: true);
      await _applyAudioFilters();
      if (resumeAt > const Duration(seconds: 2)) {
        await Future.delayed(const Duration(milliseconds: 350));
        await player.seek(resumeAt);
      }
    } catch (e) {
      lastError = 'No se pudo reproducir: $e';
      isBuffering = false;
      notifyListeners();
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    normalizeLoudness = prefs.getBool('normalize_loudness') ?? true;
    eqEnabled = prefs.getBool('eq_enabled') ?? false;
    activePreset = prefs.getString('eq_preset') ?? 'Flat';
    final savedGains = prefs.getStringList('eq_gains');
    if (savedGains != null && savedGains.length == 10) {
      eqGains = savedGains.map((e) => double.tryParse(e) ?? 0.0).toList();
    }

    allTracks = await db.loadTracks(DatabaseService.defaultPlaylistId);
    final savedSort = prefs.getInt('sort_mode') ?? SortMode.oldest.index;
    sortMode = SortMode.values[savedSort.clamp(0, SortMode.values.length - 1)];

    // Restore exact saved queue order if available (prevents losing queue after restart)
    final savedQueueIds = prefs.getStringList('last_queue_ids');
    if (savedQueueIds != null && savedQueueIds.isNotEmpty) {
      final byId = {for (final t in allTracks) t.videoId: t};
      final restored = <TrackItem>[];
      for (final id in savedQueueIds) {
        final item = byId.remove(id);
        if (item != null) restored.add(item);
      }
      restored.addAll(byId.values);
      displayTracks = restored;
      _restoredLocalQueue = true;
    } else {
      _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
    }
    queue = List.of(displayTracks);

    // Restore last played track & timestamp across restarts
    final lastVid = prefs.getString('last_video_id');
    final lastPosMs = prefs.getInt('last_position_ms') ?? 0;
    if (lastVid != null && lastVid.isNotEmpty) {
      final idx = queue.indexWhere((t) => t.videoId == lastVid);
      if (idx >= 0) {
        currentIndex = idx;
        _pendingRestorePosMs = lastPosMs;
        positionNotifier.value = Duration(milliseconds: lastPosMs);
        unawaited(yt.prefetch(lastVid));
      }
    }

    isLoadingLibrary = false;
    notifyListeners();
    await _configureMpvReconnect();
    await _applyAudioFilters();
    unawaited(checkRemoteHandoff());
    unawaited(_pullCloudPlaylistOrder());
  }

  Future<void> _configureMpvReconnect() async {
    final native = player.platform;
    if (native is! NativePlayer) return;
    try {
      await native.setProperty('cache', 'yes');
      await native.setProperty('demuxer-max-bytes', '32MiB');
      await native.setProperty('demuxer-readahead-secs', '30');
      await native.setProperty('network-timeout', '20');
      await native.setProperty('volume-max', '150');
      await native.setProperty('audio-resample-cutoff', '0.96');
      await native.setProperty(
        'stream-lavf-o',
        'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_on_http_error=4xx,5xx,reconnect_delay_max=5',
      );
    } catch (_) {}
  }

  Future<void> _pullCloudPlaylistOrder() async {
    // Keep the user's restored local queue/track intact across app updates & restarts
    if (_restoredLocalQueue || isPlaying) return;
    final remote = await cloudSync.fetchPlaylistOrder();
    if (remote == null || remote.videoIds.isEmpty) return;
    final currentVid = currentTrack?.videoId;
    final byId = {for (final t in allTracks) t.videoId: t};
    final reordered = <TrackItem>[];
    for (final id in remote.videoIds) {
      final t = byId.remove(id);
      if (t != null) reordered.add(t);
    }
    reordered.addAll(byId.values);
    if (reordered.isNotEmpty) {
      displayTracks = reordered;
      final modeIdx = SortMode.values.indexWhere((m) => m.name == remote.sortMode);
      if (modeIdx >= 0) sortMode = SortMode.values[modeIdx];
      queue = List.of(displayTracks);
      if (currentVid != null) {
        final newIdx = queue.indexWhere((t) => t.videoId == currentVid);
        if (newIdx >= 0) currentIndex = newIdx;
      }
      notifyListeners();
    }
  }

  Future<void> setSortMode(SortMode mode) async {
    sortMode = mode;
    _rebuildDisplayTracks(reshuffle: mode == SortMode.shuffled);
    final current = currentTrack;
    if (current != null) {
      final rest = displayTracks.where((t) => t.videoId != current.videoId).toList();
      queue = [current, ...rest];
      currentIndex = 0;
    } else {
      queue = List.of(displayTracks);
    }
    notifyListeners();
    unawaited(_saveLocalPlaybackState());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('sort_mode', mode.index);
    unawaited(cloudSync.pushPlaylistOrder(
      mode.name,
      displayTracks.map((t) => t.videoId).toList(),
    ));
  }

  void _rebuildDisplayTracks({bool reshuffle = false}) {
    final list = List<TrackItem>.from(allTracks);
    switch (sortMode) {
      case SortMode.oldest:
        list.sort((a, b) => a.position.compareTo(b.position));
      case SortMode.newest:
        list.sort((a, b) => b.position.compareTo(a.position));
      case SortMode.az:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case SortMode.za:
        list.sort((a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()));
      case SortMode.shuffled:
        if (reshuffle || displayTracks.isEmpty) {
          list.shuffle(Random());
        } else {
          return;
        }
    }
    displayTracks = list;
  }

  Future<({int count, String? error})> syncPlaylist([
    String playlistUrlOrId = DatabaseService.defaultPlaylistId,
  ]) async {
    if (isSyncing) return (count: allTracks.length, error: null);
    isSyncing = true;
    notifyListeners();
    try {
      final fetched = await yt.fetchPlaylistTracks(playlistUrlOrId);
      if (fetched.isEmpty) {
        return (count: allTracks.length, error: 'La playlist está vacía o es privada');
      }
      await db.saveTracks(DatabaseService.defaultPlaylistId, fetched);
      allTracks = await db.loadTracks(DatabaseService.defaultPlaylistId);
      _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
      if (currentTrack == null) {
        queue = List.of(displayTracks);
      } else {
        final existingIds = queue.map((t) => t.videoId).toSet();
        final newOnes = allTracks.where((t) => !existingIds.contains(t.videoId)).toList();
        if (newOnes.isNotEmpty) {
          queue = [...queue, ...newOnes];
        }
      }
      unawaited(_saveLocalQueueIds());
      return (count: allTracks.length, error: null);
    } catch (e) {
      return (count: allTracks.length, error: '$e');
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> playFromList(List<TrackItem> sourceList, int index) async {
    queue = List.of(sourceList);
    await playAt(index);
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= queue.length) return;
    unawaited(_flushListeningSession());
    currentIndex = index;
    final track = queue[index];
    isBuffering = true;
    lastError = null;
    _retriedVideoId = null;
    lyrics = [];
    mediaHandler?.syncTrack(track, Duration(seconds: track.durationSeconds));
    mediaHandler?.syncState(
      isPlaying: true,
      isBuffering: true,
      position: Duration.zero,
      track: track,
    );
    notifyListeners();

    try {
      Media media;
      final preloaded = yt.getPreloadedPath(track.videoId);
      if (track.isDownloaded && await File(track.localPath!).exists()) {
        media = Media(track.localPath!);
        activeCodec = 'OFFLINE';
        _currentLoudnessDb = track.loudnessDb;
      } else if (preloaded != null) {
        media = Media(preloaded);
        activeCodec = 'INSTANT OPUS';
        _currentLoudnessDb = track.loudnessDb;
      } else {
        final stream = await yt.getAudioStream(track.videoId);
        media = Media(stream.url, httpHeaders: stream.headers);
        activeCodec = stream.codec;
        _currentLoudnessDb = stream.loudnessDb;
        if ((stream.loudnessDb - track.loudnessDb).abs() > 0.05) {
          unawaited(db.updateLoudnessDb(track.videoId, stream.loudnessDb));
        }
        if (track.artist.isEmpty && stream.author.isNotEmpty) {
          final updated = track.copyWith(artist: stream.author);
          queue[index] = updated;
          mediaHandler?.syncTrack(updated, Duration(seconds: updated.durationSeconds));
        }
      }

      await player.open(media, play: true);
      _hasOpenedCurrent = true;
      await _applyAudioFilters();
      unawaited(_saveLocalPlaybackState());
      unawaited(cloudSync.pushPlaybackState(
        track: queue[index],
        position: Duration.zero,
        isPlaying: true,
      ));
      unawaited(cloudSync.pushPlaylistOrder(
        sortMode.name,
        queue.map((t) => t.videoId).toList(),
      ));

      // Preload next track audio file into temp cache for <0.1s skip!
      if (settings.preloadNextTrack && !settings.dataSaver) {
        if (index + 1 < queue.length) {
          unawaited(yt.preloadAudioFile(queue[index + 1].videoId));
        }
        if (index + 2 < queue.length) {
          unawaited(yt.prefetch(queue[index + 2].videoId));
        }
      }
      if (settings.autoTranslateLyrics) {
        showSpanishTranslation = true;
      }
      unawaited(_loadLyricsFor(queue[index]));
    } catch (e) {
      debugPrint('Playback error for ${track.title}: $e');
      lastError = 'No se pudo reproducir: $e';
      isBuffering = false;
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (currentTrack != null && !_hasOpenedCurrent) {
      final restoreMs = _pendingRestorePosMs;
      _pendingRestorePosMs = 0;
      await playAt(currentIndex);
      if (restoreMs > 1500) {
        await Future.delayed(const Duration(milliseconds: 450));
        await seek(Duration(milliseconds: restoreMs));
      }
      return;
    }
    await player.playOrPause();
    unawaited(_saveLocalPlaybackState());
  }

  Future<void> next() async {
    if (currentIndex + 1 < queue.length) {
      await playAt(currentIndex + 1);
    }
  }

  Future<void> previous() async {
    if (position.inSeconds > 3) {
      await player.seek(Duration.zero);
    } else if (currentIndex > 0) {
      await playAt(currentIndex - 1);
    }
  }

  Future<void> seek(Duration target) => player.seek(target);

  /// Real shuffle of the visible playlist & queue (keeps currently playing track at index 0)
  void shuffleQueue() {
    if (allTracks.isEmpty) return;
    sortMode = SortMode.shuffled;
    final rng = Random();
    final current = currentTrack;
    final rest = List<TrackItem>.from(allTracks);
    if (current != null) {
      rest.removeWhere((t) => t.videoId == current.videoId);
    }
    rest.shuffle(rng);
    if (current != null) {
      displayTracks = [current, ...rest];
      queue = List.of(displayTracks);
      currentIndex = 0;
    } else {
      displayTracks = rest;
      queue = List.of(displayTracks);
      currentIndex = 0;
      unawaited(playAt(0));
    }
    notifyListeners();
    unawaited(_saveLocalPlaybackState());
    unawaited(_saveLocalQueueIds());
    unawaited(cloudSync.pushPlaylistOrder(
      SortMode.shuffled.name,
      displayTracks.map((t) => t.videoId).toList(),
    ));
  }

  void reorderQueue(int oldUpNextIndex, int newUpNextIndex) {
    final base = currentIndex + 1;
    final oldIdx = base + oldUpNextIndex;
    var newIdx = base + newUpNextIndex;
    if (newIdx > oldIdx) newIdx -= 1;
    final item = queue.removeAt(oldIdx);
    queue.insert(newIdx, item);
    displayTracks = List.of(queue);
    notifyListeners();
    unawaited(_saveLocalPlaybackState());
    unawaited(_saveLocalQueueIds());
    unawaited(cloudSync.pushPlaylistOrder(
      sortMode.name,
      displayTracks.map((t) => t.videoId).toList(),
    ));
  }

  Future<void> toggleNormalization(bool enabled) async {
    normalizeLoudness = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('normalize_loudness', enabled);
    await _applyAudioFilters();
  }

  Future<void> setEqPreset(EqPreset preset) async {
    activePreset = preset.name;
    eqGains = List.of(preset.gains);
    eqEnabled = preset.name != 'Flat';
    notifyListeners();
    await _saveEqPrefs();
    await _applyAudioFilters();
  }

  Future<void> setEqBand(int bandIndex, double gainDb) async {
    eqGains[bandIndex] = gainDb.clamp(-12.0, 12.0);
    activePreset = 'Custom';
    eqEnabled = true;
    notifyListeners();
    await _saveEqPrefs();
    await _applyAudioFilters();
  }

  Future<void> toggleEq(bool enabled) async {
    eqEnabled = enabled;
    notifyListeners();
    await _saveEqPrefs();
    await _applyAudioFilters();
  }

  Future<void> _saveEqPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('eq_enabled', eqEnabled);
    await prefs.setString('eq_preset', activePreset);
    await prefs.setStringList('eq_gains', eqGains.map((e) => e.toString()).toList());
  }

  Future<void> refreshAudioFilters() => _applyAudioFilters();

  Future<void> _applyAudioFilters() async {
    final native = player.platform;
    if (native is! NativePlayer) return;

    final isDynamic =
        normalizeLoudness && settings.normalizationMode == NormalizationMode.dynamic;

    final filters = <String>[];
    if (isDynamic && _lavfiAlimiterSupported) {
      filters.add('dynaudnorm=f=250:g=21:p=0.92:m=6:s=12');
    }
    if (eqEnabled) {
      const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
      for (var i = 0; i < 10; i++) {
        final g = eqGains[i];
        if (g.abs() >= 0.2) {
          filters.add('equalizer=f=${freqs[i]}:t=o:w=1.0:g=${g.toStringAsFixed(1)}');
        }
      }
    }
    if (normalizeLoudness && _lavfiAlimiterSupported) {
      // Peak limiter must always be last in the af chain (after EQ)
      filters.add('alimiter=limit=0.95:attack=5:release=50');
    }

    try {
      await native.setProperty('af', filters.join(','));
    } catch (e) {
      debugPrint('[CARLITOS_AUDIO] af property failed ($e)');
      _lavfiAlimiterSupported = false;
    }

    double targetVolume = 100.0;
    if (normalizeLoudness) {
      if (isDynamic && _lavfiAlimiterSupported) {
        // Dynamic mode uses dynaudnorm + alimiter; keep setVolume at 100 to avoid double scaling
        targetVolume = 100.0;
      } else {
        // Faithful mode (Option A): expanded -8 dB .. +8 dB range
        final clampedDb = _currentLoudnessDb.clamp(-8.0, 8.0);
        final rawVol = 100.0 * math.pow(10.0, -clampedDb / 20.0);
        // Safety rule: if alimiter failed/unavailable on Android, NEVER exceed 100.0
        final maxVol = (Platform.isAndroid && !_lavfiAlimiterSupported) ? 100.0 : 150.0;
        targetVolume = rawVol.clamp(40.0, maxVol).toDouble();
      }
    }

    try {
      await player.setVolume(targetVolume);
    } catch (_) {}

    debugPrint(
      '[CARLITOS_AUDIO] mode=${settings.normalizationMode.name} '
      'alimiterSupported=$_lavfiAlimiterSupported '
      'loudnessDb=${_currentLoudnessDb.toStringAsFixed(2)} '
      'vol=${targetVolume.toStringAsFixed(1)} '
      'af="${filters.join(',')}"',
    );
  }

  Future<void> _loadLyricsFor(TrackItem track) async {
    isLoadingLyrics = true;
    notifyListeners();
    try {
      final loaded = await lyricsService.fetchLyrics(track);
      if (currentTrack?.videoId != track.videoId) return;
      // Show original lyrics IMMEDIATELY without waiting for translation
      lyrics = loaded;
      isLoadingLyrics = false;
      notifyListeners();

      if (showSpanishTranslation && loaded.isNotEmpty) {
        isTranslatingLyrics = true;
        notifyListeners();
        final translated = await lyricsService.translateToSpanish(track, loaded);
        if (currentTrack?.videoId == track.videoId) {
          lyrics = translated;
        }
      }
    } catch (_) {
      // Ignore lyrics fetch errors
    } finally {
      isLoadingLyrics = false;
      isTranslatingLyrics = false;
      notifyListeners();
    }
  }

  Future<void> toggleSpanishTranslation() async {
    showSpanishTranslation = !showSpanishTranslation;
    notifyListeners();
    final track = currentTrack;
    if (showSpanishTranslation && track != null && lyrics.isNotEmpty) {
      isTranslatingLyrics = true;
      notifyListeners();
      try {
        final translated = await lyricsService.translateToSpanish(track, lyrics);
        if (currentTrack?.videoId == track.videoId) {
          lyrics = translated;
        }
      } finally {
        isTranslatingLyrics = false;
        notifyListeners();
      }
    }
  }

  Future<void> downloadTrackOffline(TrackItem track) async {
    if (downloadingIds.contains(track.videoId)) return;
    downloadingIds.add(track.videoId);
    notifyListeners();
    try {
      final path = await yt.downloadForOffline(track);
      await db.updateLocalPath(track.videoId, path);
      allTracks = allTracks
          .map((t) => t.videoId == track.videoId ? t.copyWith(localPath: path) : t)
          .toList();
      displayTracks = displayTracks
          .map((t) => t.videoId == track.videoId ? t.copyWith(localPath: path) : t)
          .toList();
      queue = queue
          .map((t) => t.videoId == track.videoId ? t.copyWith(localPath: path) : t)
          .toList();
    } finally {
      downloadingIds.remove(track.videoId);
      notifyListeners();
    }
  }

  Future<void> downloadNextForTravel({int count = 25}) async {
    final start = max(0, currentIndex);
    final end = min(queue.length, start + count);
    for (var i = start; i < end; i++) {
      final t = queue[i];
      if (!t.isDownloaded) {
        await downloadTrackOffline(t);
      }
    }
  }

  @override
  void dispose() {
    _listenTimer?.cancel();
    _syncPollTimer?.cancel();
    unawaited(_flushListeningSession());
    cloudSync.dispose();
    positionNotifier.dispose();
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }
}
