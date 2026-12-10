import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:media_kit/media_kit.dart' as mk;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'settings_controller.dart';

abstract class AudioEngine {
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<bool> get completedStream;
  Stream<String> get errorStream;

  Future<void> configure();
  Future<void> open(
    String uriOrPath, {
    Map<String, String>? headers,
    bool isLocal = false,
    bool play = true,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> playOrPause();
  Future<void> seek(Duration position);
  Future<void> setVolumePercent(double percent);
  Future<void> applyAudioProcessing({
    required bool normalize,
    required NormalizationMode mode,
    required double? loudnessDb,
    required bool eqEnabled,
    required List<double> eqGains,
  });
  Future<void> dispose();

  factory AudioEngine.create() {
    if (Platform.isAndroid) {
      return AndroidJustAudioEngine();
    }
    return DesktopMediaKitEngine();
  }
}

/// Android engine powered by just_audio (ExoPlayer) + native AndroidLoudnessEnhancer
/// and AndroidEqualizer for continuous, clipping-free loudness normalization.
class AndroidJustAudioEngine implements AudioEngine {
  final ja.AndroidLoudnessEnhancer _enhancer = ja.AndroidLoudnessEnhancer();
  final ja.AndroidEqualizer _equalizer = ja.AndroidEqualizer();
  late final ja.AudioPlayer _player;

  final _errorCtrl = StreamController<String>.broadcast();
  final _completedCtrl = StreamController<bool>.broadcast();
  final _subs = <StreamSubscription<dynamic>>[];

  int? _audioSessionId;
  bool _pendingEnhancerEnabled = false;
  double _pendingEnhancerDb = 0.0;
  bool _pendingEqEnabled = false;
  List<double> _pendingEqGains = const [];

  AndroidJustAudioEngine() {
    _player = ja.AudioPlayer(
      audioPipeline: ja.AudioPipeline(
        androidAudioEffects: [_enhancer, _equalizer],
      ),
      audioLoadConfiguration: const ja.AudioLoadConfiguration(
        androidLoadControl: ja.AndroidLoadControl(
          minBufferDuration: Duration(minutes: 5),
          maxBufferDuration: Duration(minutes: 5),
          bufferForPlaybackDuration: Duration(milliseconds: 1500),
          bufferForPlaybackAfterRebufferDuration: Duration(seconds: 3),
          targetBufferBytes: 12 * 1024 * 1024,
          prioritizeTimeOverSizeThresholds: false,
        ),
      ),
      handleInterruptions: false,
    );

    _subs.add(_player.processingStateStream.listen((state) {
      if (state == ja.ProcessingState.completed) {
        _completedCtrl.add(true);
      }
    }));

    _subs.add(_player.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace _) {
        _errorCtrl.add('$e');
      },
    ));

    _subs.add(_player.androidAudioSessionIdStream.listen((id) {
      if (id != null && id != _audioSessionId) {
        _audioSessionId = id;
        debugPrint('[CARLITOS_AUDIO] Android audioSessionId ready: $id');
        unawaited(_syncNativeEffects());
      }
    }));
  }

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<bool> get bufferingStream => _player.processingStateStream.map(
        (s) => s == ja.ProcessingState.loading || s == ja.ProcessingState.buffering,
      );

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration> get durationStream =>
      _player.durationStream.map((d) => d ?? Duration.zero);

  @override
  Stream<bool> get completedStream => _completedCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Future<void> configure() async {
    await _pruneJustAudioCache();
  }

  Future<void> _pruneJustAudioCache() async {
    try {
      final tmp = await getTemporaryDirectory();
      final remoteDir = Directory(p.join(tmp.path, 'just_audio_cache', 'remote'));
      if (!await remoteDir.exists()) return;
      final entities = await remoteDir.list().toList();
      final files = entities.whereType<File>().toList();
      if (files.length <= 20) return;

      final withTimes = <({File file, DateTime modified})>[];
      for (final f in files) {
        try {
          withTimes.add((file: f, modified: await f.lastModified()));
        } catch (_) {}
      }
      if (withTimes.length <= 20) return;
      withTimes.sort((a, b) => a.modified.compareTo(b.modified));
      final deleteCount = withTimes.length - 20;
      for (var i = 0; i < deleteCount; i++) {
        try {
          await withTimes[i].file.delete();
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('[CARLITOS_AUDIO] _pruneJustAudioCache error: $e');
    }
  }

  @override
  Future<void> open(
    String uriOrPath, {
    Map<String, String>? headers,
    bool isLocal = false,
    bool play = true,
  }) async {
    final ja.AudioSource source;
    if (isLocal) {
      source = ja.AudioSource.file(uriOrPath);
    } else if (uriOrPath.contains('.m3u8')) {
      source = ja.AudioSource.uri(Uri.parse(uriOrPath), headers: headers);
    } else {
      // ignore: experimental_member_use
      source = ja.LockCachingAudioSource(
        Uri.parse(uriOrPath),
        headers: headers,
      );
    }
    try {
      await _player.setAudioSource(source);
    } on ja.PlayerException catch (e) {
      debugPrint(
        '[CARLITOS_ERR] just_audio PlayerException '
        'code=${e.code} message="${e.message}" index=${e.index} isLocal=$isLocal',
      );
      rethrow;
    } on ja.PlayerInterruptedException catch (e) {
      debugPrint('[CARLITOS_ERR] just_audio interrupted: ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[CARLITOS_ERR] just_audio setAudioSource failed (isLocal=$isLocal): $e');
      rethrow;
    }
    if (play) {
      unawaited(_player.play());
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> playOrPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolumePercent(double percent) =>
      _player.setVolume((percent / 100.0).clamp(0.0, 1.0));

  @override
  Future<void> applyAudioProcessing({
    required bool normalize,
    required NormalizationMode mode,
    required double? loudnessDb,
    required bool eqEnabled,
    required List<double> eqGains,
  }) async {
    double vol = 1.0;
    double enhancerDb = 0.0;

    if (normalize) {
      if (loudnessDb == null) {
        // Unknown metadata: -3 dB safe reference headroom (70%)
        vol = 0.70;
        enhancerDb = 0.0;
      } else if (loudnessDb >= 0.0) {
        // Continuous attenuation from 1.0 at 0.0 dB down to 0.40
        vol = math.pow(10.0, -loudnessDb / 20.0).clamp(0.40, 1.0).toDouble();
        enhancerDb = 0.0;
      } else {
        // Continuous boost: 1.0 volume + proportional AndroidLoudnessEnhancer in dB
        vol = 1.0;
        final maxBoost = mode == NormalizationMode.dynamic ? 8.0 : 6.0;
        enhancerDb = (-loudnessDb).clamp(0.0, maxBoost).toDouble();
      }
    }

    _pendingEnhancerEnabled = normalize && enhancerDb > 0.05;
    _pendingEnhancerDb = enhancerDb;
    _pendingEqEnabled = eqEnabled;
    _pendingEqGains = eqGains;

    try {
      await _player.setVolume(vol);
    } catch (e) {
      debugPrint('[CARLITOS_ERR] just_audio setVolume: $e');
    }

    await _syncNativeEffects();

    debugPrint(
      '[CARLITOS_AUDIO] engine=just_audio mode=${mode.name} '
      'loudnessDb=${loudnessDb?.toStringAsFixed(2) ?? "null"} '
      'vol=${(vol * 100).toStringAsFixed(1)} '
      'enhancerDb=${enhancerDb.toStringAsFixed(2)} '
      'sessionId=$_audioSessionId',
    );
  }

  Future<void> _syncNativeEffects() async {
    if (_audioSessionId == null) return;
    try {
      await _enhancer.setEnabled(_pendingEnhancerEnabled);
      await _enhancer.setTargetGain(_pendingEnhancerDb);
    } catch (e) {
      debugPrint('[CARLITOS_ERR] AndroidLoudnessEnhancer: $e');
    }

    try {
      await _equalizer.setEnabled(_pendingEqEnabled);
      if (_pendingEqEnabled && _pendingEqGains.isNotEmpty) {
        final params = await _equalizer.parameters;
        final bands = params.bands;
        for (var i = 0; i < bands.length; i++) {
          final srcIdx = ((i / math.max(1, bands.length - 1)) *
                  (_pendingEqGains.length - 1))
              .round()
              .clamp(0, _pendingEqGains.length - 1);
          final g = _pendingEqGains[srcIdx]
              .clamp(params.minDecibels, params.maxDecibels);
          await bands[i].setGain(g);
        }
      }
    } catch (e) {
      debugPrint('[CARLITOS_ERR] AndroidEqualizer: $e');
    }
  }

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _errorCtrl.close();
    await _completedCtrl.close();
    await _player.dispose();
  }
}

/// Desktop Linux engine powered by media_kit (libmpv) with full lavfi DSP
/// (dynaudnorm, 10-band equalizer, alimiter peak protection).
class DesktopMediaKitEngine implements AudioEngine {
  late final mk.Player _player;

  DesktopMediaKitEngine() {
    _player = mk.Player(
      configuration: const mk.PlayerConfiguration(
        osc: false,
        title: 'The Final Music',
      ),
    );
  }

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<bool> get bufferingStream => _player.stream.buffering;

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  @override
  Stream<bool> get completedStream => _player.stream.completed;

  @override
  Stream<String> get errorStream => _player.stream.error;

  @override
  Future<void> configure() async {
    final native = _player.platform;
    if (native is! mk.NativePlayer) return;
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
    } catch (e) {
      debugPrint('[CARLITOS_ERR] DesktopMediaKitEngine.configure: $e');
    }
  }

  @override
  Future<void> open(
    String uriOrPath, {
    Map<String, String>? headers,
    bool isLocal = false,
    bool play = true,
  }) async {
    final media = isLocal
        ? mk.Media(uriOrPath)
        : mk.Media(uriOrPath, httpHeaders: headers);
    await _player.open(media, play: play);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> playOrPause() => _player.playOrPause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolumePercent(double percent) =>
      _player.setVolume(percent.clamp(0.0, 150.0));

  @override
  Future<void> applyAudioProcessing({
    required bool normalize,
    required NormalizationMode mode,
    required double? loudnessDb,
    required bool eqEnabled,
    required List<double> eqGains,
  }) async {
    final native = _player.platform;
    if (native is! mk.NativePlayer) return;

    final isDynamic = normalize && mode == NormalizationMode.dynamic;
    final filters = <String>[];
    double? gainDb;

    if (isDynamic) {
      filters.add('dynaudnorm=f=250:g=21:p=0.92:m=6:s=12');
    } else if (normalize) {
      // Apply real-decibel ReplayGain via native mpv `af` (`volume=...dB`) clamped
      // to [-8.0, +4.0], leaving `player.setVolume()` (cubic curve) untouched
      // strictly for user volume and avoiding double attenuation with `dynaudnorm`.
      gainDb = loudnessDb == null
          ? -3.0
          : (-loudnessDb).clamp(-8.0, 4.0).toDouble();
      filters.add('volume=${gainDb.toStringAsFixed(2)}dB');
    }
    if (eqEnabled) {
      const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
      for (var i = 0; i < math.min(10, eqGains.length); i++) {
        final g = eqGains[i];
        if (g.abs() >= 0.2) {
          filters.add('equalizer=f=${freqs[i]}:t=o:w=1.0:g=${g.toStringAsFixed(1)}');
        }
      }
    }
    if (normalize) {
      filters.add('alimiter=limit=0.95:attack=5:release=50');
    }

    final requestedAf = filters.join(',');
    try {
      await native.setProperty('af', requestedAf);
    } catch (e) {
      debugPrint('[CARLITOS_ERR] Desktop af: $e');
    }

    var activeAf = requestedAf;
    try {
      activeAf = await native.getProperty('af');
    } catch (_) {}

    debugPrint(
      '[CARLITOS_AUDIO] engine=media_kit mode=${mode.name} '
      'loudnessDb=${loudnessDb?.toStringAsFixed(2) ?? "null"} '
      'gainDb=${gainDb?.toStringAsFixed(2) ?? (isDynamic ? "dynaudnorm" : "0.00")} '
      'userVol=${_player.state.volume.toStringAsFixed(1)} '
      'af="$activeAf"',
    );
  }

  @override
  Future<void> dispose() => _player.dispose();
}
