import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_item.dart';
import 'audio_engine.dart';
import 'cloud_sync_service.dart';
import 'database_service.dart';
import 'lyrics_service.dart';
import 'media_session_handler.dart';
import 'settings_controller.dart';
import 'youtube_auth_service.dart';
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

class AudioController extends ChangeNotifier with WidgetsBindingObserver {
  final DatabaseService db;
  final YoutubeService yt;
  final LyricsService lyricsService;
  final SettingsController settings;
  final CarlitosAudioHandler? mediaHandler;
  final CloudSyncService cloudSync = CloudSyncService();
  late final AudioEngine engine;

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
  double? _currentLoudnessDb;
  int _playRequestId = 0;
  bool _appInForeground = true;
  bool _pausedByInterruption = false;
  List<WrappedSongStat> cachedRecent = [];
  List<WrappedSongStat> cachedTop = [];
  bool _statsLoaded = false;

  final List<StreamSubscription<dynamic>> _subs = [];

  final YoutubeAuthProvider ytAuth;

  AudioController({
    required this.db,
    required this.yt,
    required this.lyricsService,
    required this.settings,
    this.mediaHandler,
    YoutubeAuthProvider? ytAuth,
  }) : ytAuth = ytAuth ?? YoutubeAuthProvider.create() {
    engine = AudioEngine.create();
    this.ytAuth.addListener(notifyListeners);
    _bindPlayerStreams();
    _bindMediaHandler();
    _startListenTracker();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInForeground = state == AppLifecycleState.resumed;
  }

  Future<void> refreshHomeStats({bool force = false}) async {
    if (_statsLoaded && !force) return;
    try {
      final rec = await db.getRecentTracks(limit: 8);
      final wr = await db.getWrappedStats();
      cachedRecent = rec;
      cachedTop = wr.topSongs;
      _statsLoaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[CARLITOS_ERR] refreshHomeStats: $e');
    }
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
      if (!isPlaying && _appInForeground) {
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
    } catch (e) {
      debugPrint('[CARLITOS_ERR] _saveLocalPlaybackState: $e');
    }
  }

  Future<void> _saveLocalQueueIds() async {
    if (queue.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'last_queue_ids',
        queue.map((item) => item.videoId).toList(),
      );
    } catch (e) {
      debugPrint('[CARLITOS_ERR] _saveLocalQueueIds: $e');
    }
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
    h.onPlay = () => engine.play();
    h.onPause = () => engine.pause();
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
    _subs.add(engine.playingStream.listen((v) {
      if (isPlaying == v) return;
      isPlaying = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: position,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _subs.add(engine.bufferingStream.listen((v) {
      if (isBuffering == v) return;
      isBuffering = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: position,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _subs.add(engine.positionStream.listen((v) {
      if (v > Duration.zero) _lastKnownPos = v;
      positionNotifier.value = v;
    }));
    _subs.add(engine.durationStream.listen((v) {
      duration = v;
      final t = currentTrack;
      if (t != null && v > Duration.zero) {
        mediaHandler?.syncTrack(t, v);
      }
      notifyListeners();
    }));
    _subs.add(engine.completedStream.listen((completed) {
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
    _subs.add(engine.errorStream.listen((err) {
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
    final reqId = ++_playRequestId;
    _isRecoveringEof = true;
    try {
      isBuffering = true;
      lastError = null;
      notifyListeners();
      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: false,
        useAltClient: true,
      );
      if (reqId != _playRequestId) return;
      activeCodec = stream.codec;
      _currentLoudnessDb = stream.loudnessDb;
      await _applyAudioFilters();
      try {
        await engine.open(stream.url, headers: stream.headers, play: true);
      } catch (openErr) {
        debugPrint('[CARLITOS_ERR] fallback stream open failed, trying local cache: $openErr');
        await yt.preloadAudioFile(track.videoId);
        if (reqId != _playRequestId) return;
        final cachedPath = yt.getPreloadedPath(track.videoId);
        if (cachedPath == null) rethrow;
        activeCodec = 'CACHED AUDIO';
        await engine.open(cachedPath, isLocal: true, play: true);
      }
      if (reqId != _playRequestId) return;
      if (resumeAt > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 350));
        if (reqId != _playRequestId) return;
        await engine.seek(resumeAt);
      }
    } catch (e) {
      debugPrint('[CARLITOS_ERR] _recoverAtPosition failed: $e');
      if (reqId == _playRequestId) {
        await next();
      }
    } finally {
      _isRecoveringEof = false;
    }
  }

  Future<void> _retryWithFallback(TrackItem track) async {
    final reqId = ++_playRequestId;
    final resumeAt = _lastKnownPos;
    try {
      if (track.isDownloaded) {
        try {
          final f = File(track.localPath!);
          if (await f.exists()) await f.delete();
        } catch (e) {
          debugPrint('[CARLITOS_ERR] cleanup corrupt offline file: $e');
        }
        await db.updateLocalPath(track.videoId, null);
        _updateTrackInLists(track.videoId, (t) => TrackItem(
          videoId: t.videoId,
          title: t.title,
          artist: t.artist,
          durationSeconds: t.durationSeconds,
          thumbnailUrl: t.thumbnailUrl,
          position: t.position,
          localPath: null,
          loudnessDb: t.loudnessDb,
        ));
      }
      isBuffering = true;
      lastError = null;
      notifyListeners();
      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: false,
        useAltClient: true,
      );
      if (reqId != _playRequestId) return;
      activeCodec = stream.codec;
      _currentLoudnessDb = stream.loudnessDb;
      await _applyAudioFilters();
      try {
        await engine.open(stream.url, headers: stream.headers, play: true);
      } catch (openErr) {
        debugPrint('[CARLITOS_ERR] fallback stream open failed, trying local cache: $openErr');
        await yt.preloadAudioFile(track.videoId);
        if (reqId != _playRequestId) return;
        final cachedPath = yt.getPreloadedPath(track.videoId);
        if (cachedPath == null) rethrow;
        activeCodec = 'CACHED AUDIO';
        await engine.open(cachedPath, isLocal: true, play: true);
      }
      if (reqId != _playRequestId) return;
      if (resumeAt > const Duration(seconds: 2)) {
        await Future.delayed(const Duration(milliseconds: 350));
        if (reqId != _playRequestId) return;
        await engine.seek(resumeAt);
      }
    } catch (e) {
      if (reqId != _playRequestId) return;
      lastError = 'No se pudo reproducir: $e';
      isBuffering = false;
      notifyListeners();
    }
  }

  void _updateTrackInLists(String videoId, TrackItem Function(TrackItem) updater) {
    final aIdx = allTracks.indexWhere((t) => t.videoId == videoId);
    if (aIdx >= 0) allTracks[aIdx] = updater(allTracks[aIdx]);
    final dIdx = displayTracks.indexWhere((t) => t.videoId == videoId);
    if (dIdx >= 0) displayTracks[dIdx] = updater(displayTracks[dIdx]);
    final qIdx = queue.indexWhere((t) => t.videoId == videoId);
    if (qIdx >= 0) queue[qIdx] = updater(queue[qIdx]);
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
    unawaited(ytAuth.init());
    await _configureAudioSession();
    await engine.configure();
    await _applyAudioFilters();
    unawaited(refreshHomeStats());
    unawaited(checkRemoteHandoff());
    unawaited(_pullCloudPlaylistOrder());
  }

  Future<void> _configureAudioSession() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _subs.add(session.becomingNoisyEventStream.listen((_) {
        if (isPlaying) {
          debugPrint('[CARLITOS_AUDIO] becomingNoisy -> pausing playback');
          unawaited(engine.pause());
        }
      }));
      _subs.add(session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              unawaited(engine.setVolumePercent(30.0));
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (isPlaying) {
                _pausedByInterruption = true;
                unawaited(engine.pause());
              }
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              unawaited(_applyAudioFilters());
            case AudioInterruptionType.pause:
              if (_pausedByInterruption) {
                _pausedByInterruption = false;
                unawaited(engine.play());
              }
            case AudioInterruptionType.unknown:
              _pausedByInterruption = false;
          }
        }
      }));
    } catch (e) {
      debugPrint('[CARLITOS_ERR] _configureAudioSession: $e');
    }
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

  Future<({int count, int unavailableCount, int duplicateCount, String? error})>
      syncPlaylist([
    String playlistUrlOrId = DatabaseService.defaultPlaylistId,
  ]) async {
    if (isSyncing) {
      return (
        count: allTracks.length,
        unavailableCount: 0,
        duplicateCount: 0,
        error: null,
      );
    }
    isSyncing = true;
    notifyListeners();
    try {
      final fetched = await yt.fetchPlaylistTracks(playlistUrlOrId);
      if (fetched.tracks.isEmpty) {
        return (
          count: allTracks.length,
          unavailableCount: fetched.unavailableCount,
          duplicateCount: fetched.duplicateCount,
          error: 'La playlist está vacía o es privada',
        );
      }
      await db.saveTracks(DatabaseService.defaultPlaylistId, fetched.tracks);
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
      return (
        count: allTracks.length,
        unavailableCount: fetched.unavailableCount,
        duplicateCount: fetched.duplicateCount,
        error: null,
      );
    } catch (e) {
      return (
        count: allTracks.length,
        unavailableCount: 0,
        duplicateCount: 0,
        error: '$e',
      );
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
    final reqId = ++_playRequestId;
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
      String sourceUri;
      Map<String, String>? headers;
      bool isLocal = false;
      final preloaded = yt.getPreloadedPath(track.videoId);
      if (track.isDownloaded && await File(track.localPath!).exists()) {
        if (reqId != _playRequestId) return;
        sourceUri = track.localPath!;
        isLocal = true;
        activeCodec = 'OFFLINE';
        _currentLoudnessDb = track.loudnessDb;
      } else if (preloaded != null) {
        sourceUri = preloaded;
        isLocal = true;
        activeCodec = 'INSTANT OPUS';
        _currentLoudnessDb = track.loudnessDb;
      } else {
        final stream = await yt.getAudioStream(
          track.videoId,
          preferAacOrHls: Platform.isAndroid,
        );
        if (reqId != _playRequestId) return;
        sourceUri = stream.url;
        headers = stream.headers;
        activeCodec = stream.codec;
        _currentLoudnessDb = stream.loudnessDb;
        if (stream.loudnessDb != null &&
            (track.loudnessDb == null || (stream.loudnessDb! - track.loudnessDb!).abs() > 0.05)) {
          unawaited(db.updateLoudnessDb(track.videoId, stream.loudnessDb!));
          _updateTrackInLists(track.videoId, (t) => t.copyWith(loudnessDb: stream.loudnessDb));
        }
        if (track.artist.isEmpty && stream.author.isNotEmpty) {
          final updated = track.copyWith(artist: stream.author);
          _updateTrackInLists(track.videoId, (t) => t.copyWith(artist: stream.author));
          mediaHandler?.syncTrack(updated, Duration(seconds: updated.durationSeconds));
        }
      }

      if (reqId != _playRequestId) return;
      // Apply volume & enhancer BEFORE opening the new track so previous volume never bleeds in
      await _applyAudioFilters();
      await engine.open(sourceUri, headers: headers, isLocal: isLocal, play: true);
      if (reqId != _playRequestId) return;
      _hasOpenedCurrent = true;
      unawaited(_saveLocalPlaybackState());
      final activeTrack = currentTrack ?? track;
      unawaited(cloudSync.pushPlaybackState(
        track: activeTrack,
        position: Duration.zero,
        isPlaying: true,
      ));
      unawaited(cloudSync.pushPlaylistOrder(
        sortMode.name,
        queue.map((t) => t.videoId).toList(),
      ));

      // Preload next track audio file into temp cache for <0.1s skip!
      if (settings.preloadNextTrack && !settings.dataSaver) {
        if (currentIndex + 1 < queue.length) {
          unawaited(yt.preloadAudioFile(queue[currentIndex + 1].videoId));
        }
        if (currentIndex + 2 < queue.length) {
          unawaited(yt.prefetch(queue[currentIndex + 2].videoId));
        }
      }
      if (settings.autoTranslateLyrics) {
        showSpanishTranslation = true;
      }
      unawaited(_loadLyricsFor(activeTrack));
    } catch (e) {
      if (reqId != _playRequestId) return;
      debugPrint('Playback error for ${track.title}: $e');
      if (_retriedVideoId != track.videoId) {
        _retriedVideoId = track.videoId;
        unawaited(_retryWithFallback(track));
        return;
      }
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
    await engine.playOrPause();
    unawaited(_saveLocalPlaybackState());
  }

  Future<void> next() async {
    if (currentIndex + 1 < queue.length) {
      await playAt(currentIndex + 1);
    }
  }

  Future<void> previous() async {
    if (position.inSeconds > 3) {
      await engine.seek(Duration.zero);
    } else if (currentIndex > 0) {
      await playAt(currentIndex - 1);
    }
  }

  Future<void> seek(Duration target) => engine.seek(target);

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
    if (queue.length < 2) return;
    final base = currentIndex + 1;
    final oldIdx = base + oldUpNextIndex;
    var newIdx = base + newUpNextIndex;
    if (newIdx > oldIdx) newIdx -= 1;
    if (oldIdx < 0 || oldIdx >= queue.length) return;
    newIdx = newIdx.clamp(0, queue.length - 1);
    if (oldIdx == newIdx) return;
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
    await engine.applyAudioProcessing(
      normalize: normalizeLoudness,
      mode: settings.normalizationMode,
      loudnessDb: _currentLoudnessDb,
      eqEnabled: eqEnabled,
      eqGains: eqGains,
    );
  }

  Future<void> _loadLyricsFor(TrackItem track) async {
    isLoadingLyrics = true;
    notifyListeners();
    try {
      final durSec = duration.inSeconds > 0 ? duration.inSeconds : track.durationSeconds;
      final loaded = await lyricsService.fetchLyrics(
        track,
        actualDurationSec: durSec,
      );
      if (currentTrack?.videoId != track.videoId) return;
      // Show original lyrics IMMEDIATELY without waiting for translation
      lyrics = loaded;
      isLoadingLyrics = false;
      notifyListeners();

      if (showSpanishTranslation && loaded.isNotEmpty) {
        isTranslatingLyrics = true;
        notifyListeners();
        final translated = await lyricsService.translateToSpanish(track, loaded);
        if (currentTrack?.videoId != track.videoId) return;
        lyrics = translated;
      }
    } catch (e) {
      debugPrint('[CARLITOS_LYRICS] _loadLyricsFor error: $e');
    } finally {
      if (currentTrack?.videoId == track.videoId) {
        isLoadingLyrics = false;
        isTranslatingLyrics = false;
        notifyListeners();
      }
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
      _updateTrackInLists(track.videoId, (t) => t.copyWith(localPath: path));
    } catch (e) {
      debugPrint('[CARLITOS_ERR] downloadTrackOffline(${track.videoId}): $e');
    } finally {
      downloadingIds.remove(track.videoId);
      notifyListeners();
    }
  }

  Future<void> downloadNextForTravel({int count = 25}) async {
    final start = max(0, currentIndex);
    final end = min(queue.length, start + count);
    final targets = queue.sublist(start, end);
    for (final t in targets) {
      if (!t.isDownloaded) {
        await downloadTrackOffline(t);
      }
    }
  }

  Future<({bool added, bool alreadyExists, String? error})>
      addTrackToYouTubePlaylist(
    TrackItem track, {
    String playlistId = DatabaseService.defaultPlaylistId,
  }) async {
    try {
      // 1. Anti-duplicados local antes de gastar cuota de YouTube Data API.
      final existsInMemory = allTracks.any((t) => t.videoId == track.videoId);
      if (existsInMemory || await db.trackExists(playlistId, track.videoId)) {
        return (added: false, alreadyExists: true, error: null);
      }

      // 2. Obtener token OAuth (interactivo si aún no hay sesión).
      var token = await ytAuth.getAccessToken(allowInteractive: true);
      try {
        await yt.addVideoToPlaylist(
          playlistId: playlistId,
          videoId: track.videoId,
          accessToken: token,
        );
      } on YoutubeApiUnauthorizedException {
        // Sesión Testing de 7 días vencida o token revocado: limpiar y re-autenticar.
        await ytAuth.invalidateAndClear(clearRefresh: true);
        final reSignedIn = await ytAuth.signIn();
        if (!reSignedIn) {
          return (
            added: false,
            alreadyExists: false,
            error: 'Sesión expirada. Vuelve a iniciar sesión con Google.',
          );
        }
        token = await ytAuth.getAccessToken(allowInteractive: false);
        await yt.addVideoToPlaylist(
          playlistId: playlistId,
          videoId: track.videoId,
          accessToken: token,
        );
      }

      // 3. Inserción optimista en SQLite, listas en memoria, cola y Supabase.
      final inserted = await db.insertTrackOptimistic(playlistId, track);
      allTracks = [
        inserted,
        for (final t in allTracks) t.copyWith(position: t.position + 1),
      ];
      if (!displayTracks.any((t) => t.videoId == inserted.videoId)) {
        displayTracks = [inserted, ...displayTracks];
      }
      if (!queue.any((t) => t.videoId == inserted.videoId)) {
        final insertIdx =
            (currentIndex >= 0 && currentIndex < queue.length)
                ? currentIndex + 1
                : 0;
        queue = [
          ...queue.sublist(0, insertIdx),
          inserted,
          ...queue.sublist(insertIdx),
        ];
      }
      unawaited(_saveLocalQueueIds());
      unawaited(cloudSync.pushPlaylistOrder(
        sortMode.name,
        queue.map((t) => t.videoId).toList(),
      ));
      notifyListeners();
      return (added: true, alreadyExists: false, error: null);
    } on YoutubeAuthException catch (e) {
      return (added: false, alreadyExists: false, error: e.message);
    } catch (e) {
      return (added: false, alreadyExists: false, error: e.toString());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ytAuth.removeListener(notifyListeners);
    ytAuth.dispose();
    _listenTimer?.cancel();
    _syncPollTimer?.cancel();
    unawaited(_flushListeningSession());
    cloudSync.dispose();
    yt.dispose();
    positionNotifier.dispose();
    for (final s in _subs) {
      s.cancel();
    }
    unawaited(engine.dispose());
    super.dispose();
  }
}
