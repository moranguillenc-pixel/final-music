import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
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
  int lyricsOffsetMs = 0;

  // Offline download progress
  final Set<String> downloadingIds = {};

  // Playlist filter metadata (manual genre overrides + synced lyrics index)
  Map<String, String> customGenres = {};
  Set<String> syncedLyricsIds = {};

  // Queue lock ("Yo" full-round lock) + frozen checkpoint when listening to another playlist
  bool yoQueueLocked = false;
  bool isPlayingYoQueue = true;
  List<String> _frozenYoQueueIds = [];
  String? _frozenYoVideoId;
  int _frozenYoPositionMs = 0;

  bool get isCurrentQueueLocked => isPlayingYoQueue && yoQueueLocked;
  bool get hasFrozenYoCheckpoint => !isPlayingYoQueue && _frozenYoQueueIds.isNotEmpty;
  int get frozenYoRemainingCount {
    if (_frozenYoQueueIds.isEmpty) return 0;
    if (_frozenYoVideoId == null) return _frozenYoQueueIds.length;
    final idx = _frozenYoQueueIds.indexOf(_frozenYoVideoId!);
    return idx >= 0 ? (_frozenYoQueueIds.length - idx) : _frozenYoQueueIds.length;
  }

  static const int _maxAutoReconnects = 2;
  static const Duration _bufferingWatchdogTimeout = Duration(seconds: 14);

  // Wrapped listening tracker + Cloud Handoff
  bool _isSyncingHistory = false;
  Timer? _listenTimer;
  Timer? _syncPollTimer;
  Timer? _bufferingWatchdog;
  int _sessionListenedSeconds = 0;
  TrackItem? _sessionTrack;
  RemotePlaybackState? remoteHandoff;
  String? _dismissedHandoffKey;
  int _pendingRestorePosMs = 0;
  bool _hasOpenedCurrent = false;
  String? _retriedVideoId;
  Duration _lastKnownPos = Duration.zero;
  Duration _watchdogStartPos = Duration.zero;
  bool _isLoadingNewTrack = false;
  bool _isRecoveringEof = false;
  bool _isAutoReconnecting = false;
  int _autoReconnectCount = 0;
  bool _expectingPlayback = false;
  bool _restoredLocalQueue = false;
  double? _currentLoudnessDb;
  int _playRequestId = 0;
  static const _networkChannel = MethodChannel('com.carlitos.music/network');

  bool _appInForeground = true;
  bool _pendingCloudSync = false;
  bool _pendingHistorySync = false;
  bool _isWarmingTopCache = false;
  bool _topCacheWarmedThisSession = false;
  TrackItem? _pendingLyricsTrack;
  bool _pausedByInterruption = false;
  List<WrappedSongStat> cachedRecent = [];
  List<WrappedSongStat> cachedTop = [];
  List<ArtistMix> cachedMixes = const [];
  List<TrackItem> cachedRecommendations = const [];
  bool isLoadingRecommendations = false;
  bool _recommendationsLoaded = false;
  bool _statsLoaded = false;

  final List<StreamSubscription<dynamic>> _subs = [];
  StreamSubscription<Duration>? _positionSub;

  final YoutubeAuthProvider ytAuth;

  List<PlaylistMeta> playlists = const [
    PlaylistMeta(
      id: DatabaseService.defaultPlaylistId,
      title: 'Yo',
      isEditable: true,
    ),
  ];
  String activePlaylistId = DatabaseService.defaultPlaylistId;

  PlaylistMeta get activePlaylist => playlists.firstWhere(
        (p) => p.id == activePlaylistId,
        orElse: () => const PlaylistMeta(
          id: DatabaseService.defaultPlaylistId,
          title: 'Yo',
          isEditable: true,
        ),
      );

  bool get isActivePlaylistEditable => activePlaylist.isEditable;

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
    final resumed = state == AppLifecycleState.resumed;
    if (_appInForeground && !resumed) {
      final livePos = engine.currentPosition;
      if (livePos > Duration.zero) _lastKnownPos = livePos;
      if (_positionSub != null && !_positionSub!.isPaused) {
        _positionSub!.pause();
      }
      if (currentTrack != null) {
        unawaited(_saveLocalPlaybackState());
      }
    }
    _appInForeground = resumed;
    if (resumed) {
      final livePos = engine.currentPosition;
      if (livePos > Duration.zero) _lastKnownPos = livePos;
      if (_positionSub != null && _positionSub!.isPaused) {
        _positionSub!.resume();
      }
      if (_hasOpenedCurrent || _lastKnownPos > Duration.zero) {
        positionNotifier.value = _lastKnownPos;
      }
      // Flush deferred network work accumulated while screen was off.
      final pendingTrack = _pendingLyricsTrack;
      _pendingLyricsTrack = null;
      if (pendingTrack != null && currentTrack?.videoId == pendingTrack.videoId) {
        unawaited(_loadLyricsFor(pendingTrack));
      }
      if (_pendingCloudSync) {
        _pendingCloudSync = false;
        final t = currentTrack;
        if (t != null) {
          unawaited(cloudSync.pushPlaybackState(
            track: t,
            position: _effectivePosition,
            isPlaying: isPlaying,
          ));
          unawaited(cloudSync.pushPlaylistOrder(
            sortMode.name,
            queue.map((item) => item.videoId).toList(),
          ));
        }
      }
      if (_pendingHistorySync) {
        _pendingHistorySync = false;
        unawaited(syncHistoryBatch());
      }
      if (!_topCacheWarmedThisSession) {
        unawaited(_maybeWarmTopCacheOnWifi());
      }
    }
  }

  /// Option B: caches up to the Top 100 most-listened tracks from
  /// `listening_history` ONLY on unmetered Wi-Fi (max 15 new files per
  /// session, spaced 1.5 s apart) so frequent tracks play from disk with 0 B
  /// over 5G without downloading the entire 1,956-song library.
  Future<void> _maybeWarmTopCacheOnWifi() async {
    if (_isWarmingTopCache || _topCacheWarmedThisSession) return;
    if (!_appInForeground || !settings.preloadNextTrack || settings.dataSaver) return;
    if (!await _isOnUnmeteredNetwork()) return;

    _isWarmingTopCache = true;
    try {
      final topIds = await db.getTopVideoIds(limit: 100);
      var downloaded = 0;
      const maxPerSession = 15;
      for (final id in topIds) {
        if (!_appInForeground || !settings.preloadNextTrack || settings.dataSaver) break;
        if (!await _isOnUnmeteredNetwork()) break;
        final existing = await yt.findLocalAudioPath(id);
        if (existing != null) continue;
        await yt.preloadAudioFile(id);
        downloaded++;
        if (downloaded >= maxPerSession) break;
        await Future.delayed(const Duration(milliseconds: 1500));
      }
      _topCacheWarmedThisSession = downloaded < maxPerSession;
      if (downloaded > 0) {
        debugPrint('[CARLITOS_CACHE] Top-100 Wi-Fi warm cached $downloaded new tracks');
      }
    } catch (e) {
      debugPrint('[CARLITOS_CACHE] warm error: $e');
    } finally {
      _isWarmingTopCache = false;
    }
  }

  Future<bool> _isOnUnmeteredNetwork() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _networkChannel.invokeMethod<bool>('isUnmetered');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Duration get _effectivePosition {
    if (_appInForeground) return position;
    final livePos = engine.currentPosition;
    if (livePos > Duration.zero) return livePos;
    return _lastKnownPos > Duration.zero ? _lastKnownPos : position;
  }

  static String _primaryArtistName(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\bVEVO\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\bOfficial\b', caseSensitive: false), '')
        .trim();
    final splitMatch = RegExp(
      r'\s*(?:,|&|\bft\.?|\bfeat\.?|\bfeaturing\b|\bx\b)\s*',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (splitMatch != null && splitMatch.start > 0) {
      cleaned = cleaned.substring(0, splitMatch.start).trim();
    }
    return cleaned;
  }

  List<ArtistMix> _buildArtistMixes(
    List<TrackItem> sourceTracks,
    List<WrappedSongStat> topSongs, {
    int minTracks = 4,
    int? maxCount = 6,
  }) {
    final grouped = <String, List<TrackItem>>{};
    final displayNames = <String, String>{};

    for (final tr in sourceTracks) {
      final primary = _primaryArtistName(tr.artist);
      if (primary.isEmpty || primary.toLowerCase() == 'youtube music') continue;
      final key = primary.toLowerCase();
      displayNames.putIfAbsent(key, () => primary);
      grouped.putIfAbsent(key, () => []).add(tr);
    }

    final artistPlayBoost = <String, int>{};
    for (final s in topSongs) {
      final key = _primaryArtistName(s.artist).toLowerCase();
      if (key.isEmpty) continue;
      artistPlayBoost[key] = (artistPlayBoost[key] ?? 0) + s.plays;
    }

    final mixes = <ArtistMix>[];
    for (final entry in grouped.entries) {
      if (entry.value.length < minTracks) continue;
      final tracks = entry.value;
      final name = displayNames[entry.key] ?? tracks.first.displayArtist;
      mixes.add(ArtistMix(
        artist: name,
        subtitle: '${tracks.length} ${tracks.length == 1 ? 'canción' : 'canciones'}',
        thumbnailUrl: tracks.first.thumbnailUrl,
        tracks: tracks,
      ));
    }

    mixes.sort((a, b) {
      final aKey = a.artist.toLowerCase();
      final bKey = b.artist.toLowerCase();
      final aScore = (artistPlayBoost[aKey] ?? 0) * 3 + a.tracks.length;
      final bScore = (artistPlayBoost[bKey] ?? 0) * 3 + b.tracks.length;
      return bScore.compareTo(aScore);
    });

    if (maxCount != null) {
      return mixes.take(maxCount).toList();
    }
    return mixes;
  }

  /// Returns mixes for every artist in "Yo" (cleaning " - Topic" and without
  /// the 4-track floor) so the user can search and launch any artist mix.
  Future<List<ArtistMix>> loadAllArtistMixes() async {
    final yoTracks = activePlaylistId == DatabaseService.defaultPlaylistId
        ? allTracks
        : await db.loadTracks(DatabaseService.defaultPlaylistId);
    return _buildArtistMixes(
      yoTracks,
      cachedTop,
      minTracks: 1,
      maxCount: null,
    );
  }

  Future<void> refreshHomeStats({bool force = false}) async {
    if (_statsLoaded && !force) return;
    try {
      final rec = await db.getRecentTracks(limit: 8);
      final wr = await db.getWrappedStats();
      final yoTracks = activePlaylistId == DatabaseService.defaultPlaylistId
          ? allTracks
          : await db.loadTracks(DatabaseService.defaultPlaylistId);
      cachedRecent = rec;
      cachedTop = wr.topSongs;
      cachedMixes = _buildArtistMixes(yoTracks, wr.topSongs);
      _statsLoaded = true;
      notifyListeners();
      unawaited(refreshRecommendations(force: force));
    } catch (e) {
      debugPrint('[CARLITOS_ERR] refreshHomeStats: $e');
    }
  }

  Future<void> refreshRecommendations({bool force = false}) async {
    if (settings.dataSaver && !force) return;
    if (_recommendationsLoaded && !force) return;
    if (isLoadingRecommendations) return;

    final seeds = <String>[
      for (final s in cachedTop) s.videoId,
      for (final s in cachedRecent) s.videoId,
      for (final t in allTracks.take(4)) t.videoId,
    ];
    final uniqueSeeds = seeds.toSet().take(4).toList();
    if (uniqueSeeds.isEmpty) return;

    isLoadingRecommendations = true;
    notifyListeners();
    try {
      final exclude = allTracks.map((t) => t.videoId).toSet();
      final fetched = await yt.fetchRecommendedTracks(
        uniqueSeeds,
        excludeIds: exclude,
        limit: 16,
      );
      cachedRecommendations = fetched;
      _recommendationsLoaded = true;
    } catch (e) {
      debugPrint('[CARLITOS_ERR] refreshRecommendations: $e');
    } finally {
      isLoadingRecommendations = false;
      notifyListeners();
    }
  }

  void _startListenTracker() {
    // Battery-safe tracker: 5s interval (instead of 1s), local save every 30s,
    // and cloud sync ONLY in foreground every 120s so the 5G/4G radio sleeps
    // when the screen is off.
    _listenTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (isPlaying && currentTrack != null) {
        _sessionTrack = currentTrack;
        _sessionListenedSeconds += 5;
        if (_appInForeground && _sessionListenedSeconds % 30 == 0) {
          unawaited(_saveLocalPlaybackState());
        }
        if (_appInForeground && _sessionListenedSeconds % 120 == 0) {
          unawaited(cloudSync.pushPlaybackState(
            track: currentTrack!,
            position: _effectivePosition,
            isPlaying: true,
          ));
        }
      }
    });
    _syncPollTimer = Timer.periodic(const Duration(seconds: 120), (_) {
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
      await prefs.setInt('last_position_ms', _effectivePosition.inMilliseconds);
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
    h.onPlay = _resumePlayback;
    h.onPause = _pausePlayback;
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
      if (v) {
        _expectingPlayback = true;
      } else {
        _expectingPlayback = false;
        _cancelBufferingWatchdog();
      }
      if (isPlaying == v) return;
      isPlaying = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: _effectivePosition,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _subs.add(engine.bufferingStream.listen((v) {
      if (v) {
        if (_expectingPlayback && engine.isStrictlyBuffering) {
          _armBufferingWatchdog();
        }
      } else {
        _cancelBufferingWatchdog();
      }
      if (isBuffering == v) return;
      isBuffering = v;
      mediaHandler?.syncState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        position: _effectivePosition,
        track: currentTrack,
      );
      notifyListeners();
    }));
    _positionSub = engine.positionStream.listen((v) {
      if (_isLoadingNewTrack) return;
      if (v > Duration.zero) {
        if (_bufferingWatchdog?.isActive == true &&
            v > _watchdogStartPos + const Duration(milliseconds: 500)) {
          _cancelBufferingWatchdog();
        }
        _lastKnownPos = v;
      }
      if (_appInForeground) {
        positionNotifier.value = v;
      }
    });
    _subs.add(_positionSub!);
    _subs.add(engine.durationStream.listen((v) {
      duration = v;
      final t = currentTrack;
      if (t != null && v > Duration.zero) {
        mediaHandler?.syncTrack(t, v);
        if (t.durationSeconds <= 0 && v.inSeconds > 0) {
          final secs = v.inSeconds;
          _updateTrackInLists(t.videoId, (item) => item.copyWith(durationSeconds: secs));
          unawaited(db.updateTrackDuration(t.videoId, secs));
        }
      }
      notifyListeners();
    }));
    _subs.add(engine.completedStream.listen((completed) {
      if (!completed) return;
      final t = currentTrack;
      final livePos = engine.currentPosition;
      final endPos = livePos > Duration.zero ? livePos : _lastKnownPos;
      final prematureEof = t != null &&
          duration > const Duration(seconds: 15) &&
          endPos > const Duration(seconds: 3) &&
          endPos < duration - const Duration(seconds: 4);
      if (prematureEof && !_isRecoveringEof) {
        unawaited(_recoverAtPosition(t, endPos));
        return;
      }
      _expectingPlayback = false;
      _cancelBufferingWatchdog();
      // Auto-unlock "Yo" queue once the very last song finishes cleanly!
      if (isCurrentQueueLocked && queue.isNotEmpty && currentIndex >= queue.length - 1) {
        unawaited(setYoQueueLocked(false));
      }
      next();
    }));
    _subs.add(engine.errorStream.listen((err) {
      if (err.isEmpty) return;
      final t = currentTrack;
      if (t != null && _autoReconnectCount < _maxAutoReconnects) {
        final shouldReconnect =
            _isRecoverableStreamError(err) || _retriedVideoId != t.videoId;
        if (shouldReconnect && !_isAutoReconnecting) {
          _retriedVideoId = t.videoId;
          unawaited(_reconnectTrack(t, reason: err, allowOfflineCleanup: true));
          return;
        }
      }
      _expectingPlayback = false;
      _cancelBufferingWatchdog();
      lastError = 'Audio: $err';
      isBuffering = false;
      notifyListeners();
    }));
  }

  static bool _isRecoverableStreamError(String err) {
    final lower = err.toLowerCase();
    return lower.contains('403') ||
        lower.contains('source error') ||
        lower.contains('network') ||
        lower.contains('timeout') ||
        lower.contains('timed out') ||
        lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('http') ||
        lower.contains('eof') ||
        lower.contains('host') ||
        lower.contains('reset') ||
        lower.contains('broken pipe') ||
        lower.contains('ioexception') ||
        lower.contains('failed to open') ||
        lower.contains('410') ||
        lower.contains('502') ||
        lower.contains('503') ||
        lower.contains('504');
  }

  void _cancelBufferingWatchdog() {
    _bufferingWatchdog?.cancel();
    _bufferingWatchdog = null;
  }

  void _armBufferingWatchdog() {
    if (!_expectingPlayback) return;
    if (!engine.isStrictlyBuffering) return;
    if (_bufferingWatchdog?.isActive == true) return;
    final track = currentTrack;
    if (track == null) return;
    final capturedReqId = _playRequestId;
    final startPos = _lastKnownPos;
    _watchdogStartPos = startPos;
    _bufferingWatchdog = Timer(_bufferingWatchdogTimeout, () {
      if (capturedReqId != _playRequestId) return;
      if (!_expectingPlayback || !engine.isStrictlyBuffering) return;
      if (_lastKnownPos > startPos + const Duration(milliseconds: 500)) return;
      final t = currentTrack;
      if (t == null || t.videoId != track.videoId) return;
      debugPrint(
        '[CARLITOS_AUDIO] buffering watchdog triggered (>14s stalled at ${startPos.inSeconds}s) for ${t.videoId}',
      );
      unawaited(_reconnectTrack(t, reason: 'buffering_timeout'));
    });
  }

  Future<void> _pausePlayback() async {
    _expectingPlayback = false;
    _cancelBufferingWatchdog();
    await engine.pause();
    unawaited(_saveLocalPlaybackState());
    if (_appInForeground) {
      unawaited(syncHistoryBatch());
    } else {
      _pendingHistorySync = true;
    }
  }

  /// Batch bidirectional sync of `listening_history` with Supabase.
  /// Called ONLY at startup, on pause, and on manual 🔄 sync (never per track).
  Future<void> syncHistoryBatch() async {
    if (_isSyncingHistory) return;
    _isSyncingHistory = true;
    try {
      await _flushListeningSession();
      final unsynced = await db.getUnsyncedHistory(limit: 200);
      if (unsynced.isNotEmpty) {
        final ok = await cloudSync.pushHistoryBatch(unsynced);
        if (ok) {
          final ids = unsynced
              .map((r) => (r['id'] as num?)?.toInt())
              .whereType<int>()
              .toList();
          await db.markHistorySynced(ids);
        }
      }
      final latestSynced = await db.getLatestSyncedPlayedAt();
      final remote = await cloudSync.fetchRemoteHistory(
        sincePlayedAt: latestSynced,
        limit: 500,
      );
      final merged = await db.mergeRemoteHistory(remote);
      if (merged > 0) {
        await refreshHomeStats();
      }
    } catch (e) {
      debugPrint('[CARLITOS_SYNC] syncHistoryBatch error: $e');
    } finally {
      _isSyncingHistory = false;
    }
  }

  /// Reloads playlists, tracks, and Wrapped stats immediately after importing a `.db` backup.
  Future<void> reloadLibraryAfterRestore() async {
    final prefs = await SharedPreferences.getInstance();
    playlists = await db.loadPlaylists();
    allTracks = await db.loadTracks(activePlaylistId);
    customGenres = await db.loadCustomGenres();
    syncedLyricsIds = await db.loadSyncedLyricsVideoIds();
    yoQueueLocked = prefs.getBool('yo_queue_locked') ?? false;
    _frozenYoQueueIds = prefs.getStringList('frozen_yo_queue_ids') ?? [];
    _frozenYoVideoId = prefs.getString('frozen_yo_video_id');
    _frozenYoPositionMs = prefs.getInt('frozen_yo_position_ms') ?? 0;
    _rebuildDisplayTracks(reshuffle: false);
    queue = List.of(displayTracks);
    await refreshHomeStats();
    notifyListeners();
  }

  Future<void> _resumePlayback() async {
    _expectingPlayback = true;
    await engine.play();
    if (isBuffering) {
      _armBufferingWatchdog();
    }
  }

  Future<void> _recoverAtPosition(TrackItem track, Duration resumeAt) async {
    _cancelBufferingWatchdog();
    final reqId = ++_playRequestId;
    _isRecoveringEof = true;
    _expectingPlayback = true;
    try {
      isBuffering = true;
      lastError = null;
      notifyListeners();
      _armBufferingWatchdog();
      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: _autoReconnectCount >= 2,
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

  Future<void> _reconnectTrack(
    TrackItem track, {
    required String reason,
    bool allowOfflineCleanup = false,
  }) async {
    if (_isAutoReconnecting) return;
    if (_autoReconnectCount >= _maxAutoReconnects) {
      _expectingPlayback = false;
      _cancelBufferingWatchdog();
      lastError = 'No se pudo reconectar tras $_maxAutoReconnects intentos ($reason)';
      isBuffering = false;
      notifyListeners();
      return;
    }

    _isAutoReconnecting = true;
    _autoReconnectCount += 1;
    _cancelBufferingWatchdog();
    final reqId = ++_playRequestId;
    final resumeAt = _lastKnownPos;
    debugPrint(
      '[CARLITOS_AUDIO] auto-reconnect #$_autoReconnectCount/$_maxAutoReconnects '
      'videoId=${track.videoId} resumeAt=${resumeAt.inSeconds}s reason=$reason',
    );

    try {
      if (allowOfflineCleanup && track.isDownloaded) {
        try {
          final f = File(track.localPath!);
          if (await f.exists()) await f.delete();
        } catch (e) {
          debugPrint('[CARLITOS_ERR] cleanup corrupt offline file: $e');
        }
        await db.updateLocalPath(track.videoId, null);
        _updateTrackInLists(
          track.videoId,
          (t) => t.copyWith(clearLocalPath: true),
        );
      }

      isBuffering = true;
      lastError = null;
      notifyListeners();
      if (_expectingPlayback) {
        _armBufferingWatchdog();
      }

      final stream = await yt.getAudioStream(
        track.videoId,
        forceRefresh: true,
        preferAacOrHls: _autoReconnectCount >= 2,
        useAltClient: true,
      );
      if (reqId != _playRequestId) return;
      activeCodec = stream.codec;
      _currentLoudnessDb = stream.loudnessDb;
      await _applyAudioFilters();
      if (reqId != _playRequestId) return;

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

      _hasOpenedCurrent = true;
      if (resumeAt > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 350));
        if (reqId != _playRequestId) return;
        await engine.seek(resumeAt);
      }
    } catch (e) {
      if (reqId != _playRequestId) return;
      _isLoadingNewTrack = false;
      if (_autoReconnectCount < _maxAutoReconnects) {
        _isAutoReconnecting = false;
        await _reconnectTrack(track, reason: '$e');
        return;
      }
      _expectingPlayback = false;
      _cancelBufferingWatchdog();
      lastError = 'No se pudo reproducir: $e';
      isBuffering = false;
      notifyListeners();
    } finally {
      if (reqId == _playRequestId) {
        _isAutoReconnecting = false;
      }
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

    playlists = await db.loadPlaylists();
    allTracks = await db.loadTracks(activePlaylistId);
    customGenres = await db.loadCustomGenres();
    syncedLyricsIds = await db.loadSyncedLyricsVideoIds();
    yoQueueLocked = prefs.getBool('yo_queue_locked') ?? false;
    _frozenYoQueueIds = prefs.getStringList('frozen_yo_queue_ids') ?? [];
    _frozenYoVideoId = prefs.getString('frozen_yo_video_id');
    _frozenYoPositionMs = prefs.getInt('frozen_yo_position_ms') ?? 0;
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
    unawaited(syncHistoryBatch());
    unawaited(checkRemoteHandoff());
    unawaited(_pullCloudPlaylistOrder());
    unawaited(_maybeWarmTopCacheOnWifi());
  }

  Future<void> _configureAudioSession() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _subs.add(session.becomingNoisyEventStream.listen((_) {
        if (isPlaying) {
          debugPrint('[CARLITOS_AUDIO] becomingNoisy -> pausing playback');
          unawaited(_pausePlayback());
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
                unawaited(_pausePlayback());
              }
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              unawaited(_applyAudioFilters());
            case AudioInterruptionType.pause:
              if (_pausedByInterruption) {
                _pausedByInterruption = false;
                unawaited(_resumePlayback());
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

  Future<void> setYoQueueLocked(bool locked) async {
    if (yoQueueLocked == locked) return;
    yoQueueLocked = locked;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('yo_queue_locked', locked);
  }

  Future<void> _freezeYoCheckpoint() async {
    if (!isPlayingYoQueue || queue.isEmpty) return;
    _frozenYoQueueIds = queue.map((t) => t.videoId).toList();
    _frozenYoVideoId = currentTrack?.videoId;
    _frozenYoPositionMs = _effectivePosition.inMilliseconds;
    isPlayingYoQueue = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('frozen_yo_queue_ids', _frozenYoQueueIds);
    if (_frozenYoVideoId != null) {
      await prefs.setString('frozen_yo_video_id', _frozenYoVideoId!);
    }
    await prefs.setInt('frozen_yo_position_ms', _frozenYoPositionMs);
    notifyListeners();
  }

  /// Restores the frozen "Yo" playlist queue, track, and position exactly
  /// where the user left off before switching to another playlist (e.g. Villancicos).
  Future<void> resumeYoQueue({bool autoPlay = true}) async {
    activePlaylistId = DatabaseService.defaultPlaylistId;
    allTracks = await db.loadTracks(DatabaseService.defaultPlaylistId);
    final byId = {for (final t in allTracks) t.videoId: t};
    final restored = <TrackItem>[];
    for (final id in _frozenYoQueueIds) {
      final item = byId.remove(id);
      if (item != null) restored.add(item);
    }
    // Any new tracks added while listening to another playlist go to the end
    restored.addAll(byId.values);
    if (restored.isEmpty) {
      _rebuildDisplayTracks(reshuffle: false);
      queue = List.of(displayTracks);
    } else {
      displayTracks = restored;
      queue = List.of(restored);
    }

    var targetIdx = 0;
    if (_frozenYoVideoId != null) {
      final idx = queue.indexWhere((t) => t.videoId == _frozenYoVideoId);
      if (idx >= 0) targetIdx = idx;
    }
    final restorePosMs = _frozenYoPositionMs;
    _frozenYoQueueIds = [];
    _frozenYoVideoId = null;
    _frozenYoPositionMs = 0;
    isPlayingYoQueue = true;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('frozen_yo_queue_ids');
    await prefs.remove('frozen_yo_video_id');
    await prefs.remove('frozen_yo_position_ms');
    unawaited(_saveLocalQueueIds());

    if (queue.isNotEmpty) {
      currentIndex = targetIdx;
      _pendingRestorePosMs = restorePosMs;
      if (autoPlay) {
        await playAt(targetIdx);
        if (restorePosMs > 1500) {
          await Future.delayed(const Duration(milliseconds: 450));
          await seek(Duration(milliseconds: restorePosMs));
        }
      } else {
        notifyListeners();
      }
    } else {
      notifyListeners();
    }
  }

  Future<void> setSortMode(SortMode mode) async {
    sortMode = mode;
    _rebuildDisplayTracks(reshuffle: mode == SortMode.shuffled);
    // When "Yo" queue is locked, allow sorting the visible list without scrambling the active queue!
    if (!isCurrentQueueLocked) {
      final current = currentTrack;
      if (current != null) {
        final rest = displayTracks.where((t) => t.videoId != current.videoId).toList();
        queue = [current, ...rest];
        currentIndex = 0;
      } else {
        queue = List.of(displayTracks);
      }
      unawaited(_saveLocalPlaybackState());
      unawaited(_saveLocalQueueIds());
      unawaited(cloudSync.pushPlaylistOrder(
        mode.name,
        displayTracks.map((t) => t.videoId).toList(),
      ));
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('sort_mode', mode.index);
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

  Future<void> switchPlaylist(String playlistId) async {
    if (activePlaylistId == playlistId) return;
    activePlaylistId = playlistId;
    allTracks = await db.loadTracks(playlistId);
    _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
    notifyListeners();
  }

  Future<({int count, int unavailableCount, int duplicateCount, String? error})>
      addExternalPlaylist(String playlistUrlOrId, {String? customTitle}) async {
    final targetId = yt.extractPlaylistId(playlistUrlOrId);
    if (targetId.isEmpty) {
      return (
        count: 0,
        unavailableCount: 0,
        duplicateCount: 0,
        error: 'URL o ID de playlist inválido',
      );
    }
    if (targetId == DatabaseService.defaultPlaylistId) {
      await switchPlaylist(DatabaseService.defaultPlaylistId);
      final res = await syncPlaylist(
        playlistUrlOrId: DatabaseService.defaultPlaylistId,
      );
      return (
        count: res.count,
        unavailableCount: res.unavailableCount,
        duplicateCount: res.duplicateCount,
        error: res.error,
      );
    }
    if (isSyncing) {
      return (count: allTracks.length, unavailableCount: 0, duplicateCount: 0, error: null);
    }
    isSyncing = true;
    notifyListeners();
    unawaited(syncHistoryBatch());
    try {
      final fetched = await yt.fetchPlaylistTracks(targetId);
      if (fetched.tracks.isEmpty) {
        return (
          count: 0,
          unavailableCount: fetched.unavailableCount,
          duplicateCount: fetched.duplicateCount,
          error: 'La playlist está vacía o es privada',
        );
      }
      final title = (customTitle != null && customTitle.trim().isNotEmpty)
          ? customTitle.trim()
          : (fetched.playlistTitle?.trim().isNotEmpty == true
              ? fetched.playlistTitle!.trim()
              : 'Playlist externa');
      await db.upsertPlaylist(PlaylistMeta(
        id: targetId,
        title: title,
        thumbnailUrl: fetched.tracks.first.thumbnailUrl,
        isEditable: false,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ));
      await db.saveTracks(targetId, fetched.tracks);
      playlists = await db.loadPlaylists();
      activePlaylistId = targetId;
      allTracks = await db.loadTracks(targetId);
      _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
      return (
        count: allTracks.length,
        unavailableCount: fetched.unavailableCount,
        duplicateCount: fetched.duplicateCount,
        error: null,
      );
    } catch (e) {
      return (count: 0, unavailableCount: 0, duplicateCount: 0, error: '$e');
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> removeExternalPlaylist(String playlistId) async {
    if (playlistId == DatabaseService.defaultPlaylistId) return;
    await db.deletePlaylist(playlistId);
    playlists = await db.loadPlaylists();
    if (activePlaylistId == playlistId) {
      activePlaylistId = DatabaseService.defaultPlaylistId;
      allTracks = await db.loadTracks(activePlaylistId);
      _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
    }
    notifyListeners();
  }

  Future<({int count, int unavailableCount, int duplicateCount, bool isIncremental, String? error})>
      syncPlaylist({String? playlistUrlOrId, bool fullSync = false}) async {
    final targetId = (playlistUrlOrId != null && playlistUrlOrId.trim().isNotEmpty)
        ? yt.extractPlaylistId(playlistUrlOrId)
        : activePlaylistId;

    if (targetId != activePlaylistId &&
        targetId != DatabaseService.defaultPlaylistId &&
        !playlists.any((p) => p.id == targetId)) {
      final res = await addExternalPlaylist(targetId);
      return (
        count: res.count,
        unavailableCount: res.unavailableCount,
        duplicateCount: res.duplicateCount,
        isIncremental: false,
        error: res.error,
      );
    }

    if (isSyncing) {
      return (
        count: allTracks.length,
        unavailableCount: 0,
        duplicateCount: 0,
        isIncremental: false,
        error: null,
      );
    }
    isSyncing = true;
    notifyListeners();
    unawaited(syncHistoryBatch());
    try {
      final existingTracks = !fullSync
          ? (targetId == activePlaylistId ? allTracks : await db.loadTracks(targetId))
          : const <TrackItem>[];
      final missingMetaCount = existingTracks
          .where((t) =>
              t.durationSeconds <= 0 ||
              t.artist.trim().isEmpty ||
              t.artist.trim().toLowerCase() == 'youtube music')
          .length;
      final effectiveFullSync = fullSync || missingMetaCount > 10;
      if (!fullSync && effectiveFullSync) {
        debugPrint(
          '[CARLITOS_SYNC] Auto-upgrading to fullSync to backfill $missingMetaCount tracks with missing duration/artist',
        );
      }
      final knownIds = effectiveFullSync
          ? const <String>{}
          : existingTracks.map((t) => t.videoId).toSet();
      final fetched = await yt.fetchPlaylistTracks(
        targetId,
        knownIds: knownIds,
        stopOnKnownBlock: !effectiveFullSync && knownIds.isNotEmpty,
      );
      if (!fetched.isIncremental && fetched.tracks.isEmpty) {
        return (
          count: allTracks.length,
          unavailableCount: fetched.unavailableCount,
          duplicateCount: fetched.duplicateCount,
          isIncremental: false,
          error: 'La playlist está vacía o es privada',
        );
      }
      if (fetched.isIncremental) {
        if (fetched.tracks.isNotEmpty) {
          await db.prependIncrementalTracks(targetId, fetched.tracks);
        }
      } else {
        await db.saveTracks(targetId, fetched.tracks);
      }
      if (targetId == activePlaylistId) {
        allTracks = await db.loadTracks(targetId);
        _rebuildDisplayTracks(reshuffle: sortMode == SortMode.shuffled);
        if (targetId == DatabaseService.defaultPlaylistId) {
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
        }
      }
      return (
        count: fetched.tracks.length,
        unavailableCount: fetched.unavailableCount,
        duplicateCount: fetched.duplicateCount,
        isIncremental: fetched.isIncremental,
        error: null,
      );
    } catch (e) {
      return (
        count: allTracks.length,
        unavailableCount: 0,
        duplicateCount: 0,
        isIncremental: false,
        error: '$e',
      );
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> playFromList(
    List<TrackItem> sourceList,
    int index, {
    bool isExternalContext = false,
  }) async {
    final isExternal =
        isExternalContext || activePlaylistId != DatabaseService.defaultPlaylistId;
    if (isExternal) {
      if (isPlayingYoQueue) {
        await _freezeYoCheckpoint();
      }
      isPlayingYoQueue = false;
      queue = List.of(sourceList);
      await playAt(index);
      return;
    }

    // Playing from "Yo"
    if (hasFrozenYoCheckpoint) {
      // Switching back from another playlist (e.g. Villancicos) into "Yo"
      if (yoQueueLocked) {
        await resumeYoQueue(autoPlay: false);
        final targetId =
            (index >= 0 && index < sourceList.length) ? sourceList[index].videoId : null;
        if (targetId != null) {
          final lockedIdx = queue.indexWhere((t) => t.videoId == targetId);
          if (lockedIdx >= 0) {
            await playAt(lockedIdx);
            return;
          }
        }
        await playAt(currentIndex.clamp(0, max(0, queue.length - 1)));
        return;
      } else {
        // Not locked: discard old checkpoint and play fresh from "Yo"
        _frozenYoQueueIds = [];
        _frozenYoVideoId = null;
        _frozenYoPositionMs = 0;
        isPlayingYoQueue = true;
      }
    }

    if (isCurrentQueueLocked) {
      // Keep locked queue order 100% intact; just jump to the chosen track within it.
      if (index >= 0 && index < sourceList.length) {
        final targetId = sourceList[index].videoId;
        final existingIdx = queue.indexWhere((t) => t.videoId == targetId);
        if (existingIdx >= 0) {
          await playAt(existingIdx);
          return;
        }
      }
      return;
    }

    isPlayingYoQueue = true;
    queue = List.of(sourceList);
    await playAt(index);
  }

  /// Plays a preview track immediately without modifying `allTracks`, `displayTracks`,
  /// or `activePlaylistId`.
  Future<void> previewTrack(TrackItem track) async {
    final existingIdx = queue.indexWhere((t) => t.videoId == track.videoId);
    if (existingIdx >= 0) {
      await playAt(existingIdx);
      return;
    }
    final insertIdx =
        (currentIndex >= 0 && currentIndex < queue.length) ? currentIndex + 1 : 0;
    queue = [
      ...queue.sublist(0, insertIdx),
      track,
      ...queue.sublist(insertIdx),
    ];
    await playAt(insertIdx);
  }

  /// Loads only the first InnerTube page (~100 tracks) so playback starts quickly
  /// without saving the playlist to SQLite or touching `allTracks`/`activePlaylistId`.
  Future<({int count, String? error})> playTemporaryPlaylist(
    String playlistUrlOrId,
  ) async {
    try {
      final fetched = await yt.fetchPlaylistTracks(playlistUrlOrId, maxPages: 1);
      if (fetched.tracks.isEmpty) {
        return (count: 0, error: 'La playlist está vacía o es privada');
      }
      if (isPlayingYoQueue) {
        await _freezeYoCheckpoint();
      }
      isPlayingYoQueue = false;
      queue = List.of(fetched.tracks);
      await playAt(0);
      return (count: fetched.tracks.length, error: null);
    } catch (e) {
      return (count: 0, error: '$e');
    }
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= queue.length) return;
    _cancelBufferingWatchdog();
    _autoReconnectCount = 0;
    _isAutoReconnecting = false;
    _expectingPlayback = true;
    _isLoadingNewTrack = true;
    _lastKnownPos = Duration.zero;
    positionNotifier.value = Duration.zero;
    final reqId = ++_playRequestId;
    unawaited(_flushListeningSession());
    unawaited(engine.pause());
    currentIndex = index;
    final track = queue[index];
    duration = Duration(seconds: track.durationSeconds);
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
      final localMatch = (track.isDownloaded &&
              track.localPath != null &&
              await File(track.localPath!).exists())
          ? (path: track.localPath!, isOffline: true)
          : await yt.findLocalAudioPath(track.videoId);
      if (localMatch != null) {
        if (reqId != _playRequestId) return;
        sourceUri = localMatch.path;
        isLocal = true;
        final isM4a = localMatch.path.toLowerCase().endsWith('.m4a');
        activeCodec = localMatch.isOffline
            ? 'OFFLINE'
            : (isM4a ? 'CACHE AAC' : 'CACHE OPUS');
        _currentLoudnessDb = track.loudnessDb;
      } else {
        ResolvedAudioStream stream;
        try {
          stream = await yt.getAudioStream(
            track.videoId,
            preferAacOrHls: false,
          );
        } on YoutubeStreamRejectedException catch (rej) {
          if (!rej.canFallbackToAlternative) rethrow;
          debugPrint(
            '[CARLITOS_AUDIO] $rej -> buscando alternativa disponible en YouTube',
          );
          final alt = await yt.resolveAlternativeStreamForBlockedTrack(
            blockedVideoId: track.videoId,
            title: track.title,
            artist: track.displayArtist,
            targetDurationSec: track.durationSeconds,
          );
          if (alt == null) rethrow;
          stream = alt;
        }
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
      _isLoadingNewTrack = false;
      await engine.open(sourceUri, headers: headers, isLocal: isLocal, play: true);
      if (reqId != _playRequestId) return;
      _hasOpenedCurrent = true;
      unawaited(_saveLocalPlaybackState());
      final activeTrack = currentTrack ?? track;
      if (_appInForeground) {
        unawaited(cloudSync.pushPlaybackState(
          track: activeTrack,
          position: Duration.zero,
          isPlaying: true,
        ));
        unawaited(cloudSync.pushPlaylistOrder(
          sortMode.name,
          queue.map((t) => t.videoId).toList(),
        ));
      } else {
        // Defer Supabase sync until the app returns to foreground so 5G stays asleep.
        _pendingCloudSync = true;
      }

      // Preload next track ONLY on unmetered Wi-Fi (never over 5G/cellular in background).
      if (settings.preloadNextTrack && !settings.dataSaver) {
        unawaited(_isOnUnmeteredNetwork().then((unmetered) {
          if (!unmetered) return;
          if (currentIndex + 1 < queue.length) {
            unawaited(yt.preloadAudioFile(queue[currentIndex + 1].videoId));
          }
          if (currentIndex + 2 < queue.length) {
            unawaited(yt.prefetch(queue[currentIndex + 2].videoId));
          }
        }));
      }
      if (settings.autoTranslateLyrics) {
        showSpanishTranslation = true;
      }
      if (_appInForeground) {
        unawaited(_loadLyricsFor(activeTrack));
      } else {
        _pendingLyricsTrack = activeTrack;
      }
    } catch (e) {
      if (reqId != _playRequestId) return;
      _isLoadingNewTrack = false;
      debugPrint('[CARLITOS_ERR] Playback error for ${track.title}: $e');
      if (e is! YoutubeStreamRejectedException &&
          _autoReconnectCount < _maxAutoReconnects &&
          !_isAutoReconnecting) {
        _retriedVideoId = track.videoId;
        unawaited(_reconnectTrack(track, reason: '$e', allowOfflineCleanup: true));
        return;
      }
      _expectingPlayback = false;
      _cancelBufferingWatchdog();
      lastError = e is YoutubeStreamRejectedException
          ? '$e'
          : 'No se pudo reproducir: $e';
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
    if (isPlaying) {
      await _pausePlayback();
    } else {
      await _resumePlayback();
    }
    unawaited(_saveLocalPlaybackState());
  }

  Future<void> next() async {
    if (currentIndex + 1 < queue.length) {
      await playAt(currentIndex + 1);
    }
  }

  Future<void> previous() async {
    if (_effectivePosition.inSeconds > 3) {
      await seek(Duration.zero);
    } else if (currentIndex > 0) {
      await playAt(currentIndex - 1);
    }
  }

  Future<void> seek(Duration target) {
    if (target == Duration.zero) {
      _lastKnownPos = Duration.zero;
      if (_appInForeground) {
        positionNotifier.value = Duration.zero;
      }
    }
    return engine.seek(target);
  }

  /// Real shuffle of the visible playlist & queue (keeps currently playing track at index 0).
  /// Returns `false` if blocked by the "Yo" queue lock.
  bool shuffleQueue() {
    if (isCurrentQueueLocked) return false;
    if (allTracks.isEmpty) return false;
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
    return true;
  }

  void reorderQueue(int oldUpNextIndex, int newUpNextIndex) {
    if (isCurrentQueueLocked) return;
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

  Future<void> _loadLyricsFor(
    TrackItem track, {
    bool forceRefresh = false,
  }) async {
    isLoadingLyrics = true;
    lyricsOffsetMs = 0;
    notifyListeners();
    try {
      final durSec = duration.inSeconds > 0 ? duration.inSeconds : track.durationSeconds;
      final results = await Future.wait([
        lyricsService.fetchLyrics(
          track,
          actualDurationSec: durSec,
          forceRefresh: forceRefresh,
        ),
        db.getLyricsOffsetMs(track.videoId),
      ]);
      final loaded = results[0] as List<LyricLine>;
      final savedOffset = results[1] as int;
      if (currentTrack?.videoId != track.videoId) return;
      // Show original lyrics IMMEDIATELY without waiting for translation
      lyrics = loaded;
      lyricsOffsetMs = savedOffset;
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

  Future<void> setTrackGenre(String videoId, String? genre) async {
    if (genre == null || genre.trim().isEmpty) {
      customGenres.remove(videoId);
    } else {
      customGenres[videoId] = genre.trim();
    }
    notifyListeners();
    await db.setCustomGenre(videoId, genre);
  }

  Future<void> reloadCurrentLyrics() async {
    final track = currentTrack;
    if (track == null) return;
    await _loadLyricsFor(track, forceRefresh: true);
  }

  Future<List<LyricsCandidate>> searchManualLyricsCandidates({String? customQuery}) async {
    final track = currentTrack;
    if (track == null) return const [];
    final durSec = duration.inSeconds > 0 ? duration.inSeconds : track.durationSeconds;
    return lyricsService.searchCandidates(
      track,
      actualDurationSec: durSec,
      customQuery: customQuery,
    );
  }

  Future<void> selectManualLyricsCandidate(LyricsCandidate candidate) async {
    final track = currentTrack;
    if (track == null) return;
    isLoadingLyrics = true;
    notifyListeners();
    try {
      var parsed = await lyricsService.applyManualCandidate(track, candidate);
      if (currentTrack?.videoId != track.videoId) return;
      if (parsed.any((l) => l.timestamp > Duration.zero)) {
        syncedLyricsIds.add(track.videoId);
      } else {
        syncedLyricsIds.remove(track.videoId);
      }
      if (showSpanishTranslation && parsed.isNotEmpty) {
        isTranslatingLyrics = true;
        notifyListeners();
        parsed = await lyricsService.translateToSpanish(track, parsed);
      }
      if (currentTrack?.videoId == track.videoId) {
        lyrics = parsed;
      }
    } finally {
      if (currentTrack?.videoId == track.videoId) {
        isLoadingLyrics = false;
        isTranslatingLyrics = false;
        notifyListeners();
      }
    }
  }

  Future<void> adjustLyricsOffset(int deltaMs) async {
    final track = currentTrack;
    if (track == null) return;
    lyricsOffsetMs = (lyricsOffsetMs + deltaMs).clamp(-15000, 15000);
    notifyListeners();
    await db.saveLyricsOffsetMs(track.videoId, lyricsOffsetMs);
  }

  Future<void> resetLyricsOffset() async {
    final track = currentTrack;
    if (track == null || lyricsOffsetMs == 0) return;
    lyricsOffsetMs = 0;
    notifyListeners();
    await db.saveLyricsOffsetMs(track.videoId, 0);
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

  void addToQueueNext(TrackItem track) {
    final insertIdx =
        (currentIndex >= 0 && currentIndex < queue.length) ? currentIndex + 1 : 0;
    queue = [
      ...queue.sublist(0, insertIdx),
      track,
      ...queue.sublist(insertIdx),
    ];
    unawaited(_saveLocalQueueIds());
    notifyListeners();
  }

  Future<void> deleteDownloadedTrack(TrackItem track) async {
    try {
      final path = track.localPath;
      if (path != null && path.isNotEmpty) {
        final f = File(path);
        if (await f.exists()) {
          await f.delete();
        }
      }
      await db.updateLocalPath(track.videoId, null);
      _updateTrackInLists(track.videoId, (t) => t.copyWith(clearLocalPath: true));
      notifyListeners();
    } catch (e) {
      debugPrint('[CARLITOS_ERR] deleteDownloadedTrack(${track.videoId}): $e');
    }
  }

  Future<({bool removed, String? error})> removeTrackFromYouTubePlaylist(
    TrackItem track, {
    String playlistId = DatabaseService.defaultPlaylistId,
  }) async {
    // 1. Local-first: remove from SQLite + memory immediately so UI never blocks.
    try {
      await db.deleteTrackFromPlaylist(playlistId, track.videoId);
      if (activePlaylistId == playlistId) {
        allTracks = allTracks.where((t) => t.videoId != track.videoId).toList();
        displayTracks = displayTracks.where((t) => t.videoId != track.videoId).toList();
      }
      final qIdx = queue.indexWhere((t) => t.videoId == track.videoId);
      if (qIdx >= 0) {
        queue = List.of(queue)..removeAt(qIdx);
        if (qIdx < currentIndex) {
          currentIndex -= 1;
        } else if (currentIndex >= queue.length) {
          currentIndex = queue.length - 1;
        }
      }
      if (playlistId == DatabaseService.defaultPlaylistId &&
          _frozenYoQueueIds.contains(track.videoId)) {
        _frozenYoQueueIds.removeWhere((id) => id == track.videoId);
        if (_frozenYoVideoId == track.videoId) {
          _frozenYoVideoId = _frozenYoQueueIds.isNotEmpty ? _frozenYoQueueIds.first : null;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('frozen_yo_queue_ids', _frozenYoQueueIds);
      }
      unawaited(_saveLocalQueueIds());
      notifyListeners();
    } catch (e) {
      return (removed: false, error: 'Error local SQLite: $e');
    }

    // 2. Remote best-effort: keep local deletion even if OAuth/YouTube fails.
    try {
      var token = await ytAuth.getAccessToken(allowInteractive: true);
      try {
        await yt.removeVideoFromPlaylist(
          playlistId: playlistId,
          videoId: track.videoId,
          accessToken: token,
        );
      } on YoutubeApiUnauthorizedException {
        await ytAuth.invalidateAndClear(clearRefresh: true);
        final reSignedIn = await ytAuth.signIn();
        if (!reSignedIn) {
          return (
            removed: true,
            error: 'Eliminada localmente (sesión de YouTube pendiente)',
          );
        }
        token = await ytAuth.getAccessToken(allowInteractive: false);
        await yt.removeVideoFromPlaylist(
          playlistId: playlistId,
          videoId: track.videoId,
          accessToken: token,
        );
      }
      return (removed: true, error: null);
    } catch (e) {
      debugPrint('[CARLITOS_YT] remote remove skipped (kept local): $e');
      return (
        removed: true,
        error: 'Eliminada localmente (sincronización con YouTube pendiente)',
      );
    }
  }

  Future<({bool added, bool alreadyExists, String? error})>
      addTrackToYouTubePlaylist(
    TrackItem track, {
    String playlistId = DatabaseService.defaultPlaylistId,
    int? preferredQueueIndex,
  }) async {
    // 1. Anti-duplicados local antes de modificar SQLite o llamar a YouTube.
    final existsInMemory = activePlaylistId == playlistId &&
        allTracks.any((t) => t.videoId == track.videoId);
    if (existsInMemory || await db.trackExists(playlistId, track.videoId)) {
      return (added: false, alreadyExists: true, error: null);
    }

    // 2. Local-first: insert into SQLite + memory + queue immediately.
    try {
      final inserted = await db.insertTrackOptimistic(playlistId, track);
      if (activePlaylistId == playlistId) {
        allTracks = [
          inserted,
          for (final t in allTracks) t.copyWith(position: t.position + 1),
        ];
        if (!displayTracks.any((t) => t.videoId == inserted.videoId)) {
          displayTracks = [inserted, ...displayTracks];
        }
      }
      if (playlistId == DatabaseService.defaultPlaylistId && !isPlayingYoQueue) {
        // User is listening to another playlist (e.g. Villancicos): append to the end of frozen "Yo" queue!
        if (!_frozenYoQueueIds.contains(inserted.videoId)) {
          if (preferredQueueIndex != null &&
              preferredQueueIndex >= 0 &&
              preferredQueueIndex <= _frozenYoQueueIds.length) {
            _frozenYoQueueIds.insert(preferredQueueIndex, inserted.videoId);
          } else {
            _frozenYoQueueIds.add(inserted.videoId);
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList('frozen_yo_queue_ids', _frozenYoQueueIds);
        }
      } else if (!queue.any((t) => t.videoId == inserted.videoId)) {
        // New songs go to the END of the queue (unless replacing at a specific slot)
        if (preferredQueueIndex != null &&
            preferredQueueIndex >= 0 &&
            preferredQueueIndex <= queue.length) {
          queue = [
            ...queue.sublist(0, preferredQueueIndex),
            inserted,
            ...queue.sublist(preferredQueueIndex),
          ];
        } else {
          queue = [...queue, inserted];
        }
      }
      unawaited(_saveLocalQueueIds());
      unawaited(cloudSync.pushPlaylistOrder(
        sortMode.name,
        queue.map((t) => t.videoId).toList(),
      ));
      notifyListeners();
    } catch (e) {
      return (added: false, alreadyExists: false, error: 'Error local SQLite: $e');
    }

    // 3. Remote best-effort: keep local insertion even if GoogleSignIn/YouTube fails.
    try {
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
            added: true,
            alreadyExists: false,
            error: 'Agregada localmente (sesión de YouTube pendiente)',
          );
        }
        token = await ytAuth.getAccessToken(allowInteractive: false);
        await yt.addVideoToPlaylist(
          playlistId: playlistId,
          videoId: track.videoId,
          accessToken: token,
        );
      }
      return (added: true, alreadyExists: false, error: null);
    } catch (e) {
      debugPrint('[CARLITOS_YT] remote add skipped (kept local): $e');
      return (
        added: true,
        alreadyExists: false,
        error: 'Agregada localmente (sincronización con YouTube pendiente)',
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ytAuth.removeListener(notifyListeners);
    ytAuth.dispose();
    _expectingPlayback = false;
    _cancelBufferingWatchdog();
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
