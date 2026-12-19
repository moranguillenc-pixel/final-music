import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models/track_item.dart';

typedef ResolvedAudioStream = ({
  String url,
  String codec,
  String author,
  double? loudnessDb,
  Map<String, String> headers,
});

class YoutubeStreamRejectedException implements Exception {
  final String videoId;
  final String client;
  final String status;
  final String? reason;

  const YoutubeStreamRejectedException({
    required this.videoId,
    required this.client,
    required this.status,
    this.reason,
  });

  bool get isAgeOrLoginBlocked {
    final s = status.toUpperCase();
    final r = (reason ?? '').toLowerCase();
    return s == 'LOGIN_REQUIRED' ||
        s == 'AGE_CHECK_REQUIRED' ||
        r.contains('age') ||
        r.contains('sign in') ||
        r.contains('inappropriate');
  }

  /// True when the specific videoId is blocked, age-gated, copyright-removed,
  /// or unplayable and should automatically fall back to an alternative upload.
  bool get canFallbackToAlternative {
    if (isAgeOrLoginBlocked) return true;
    final s = status.toUpperCase();
    final r = (reason ?? '').toLowerCase();
    return s == 'ERROR' ||
        s == 'UNPLAYABLE' ||
        r.contains('copyright') ||
        r.contains('removed') ||
        r.contains('unavailable') ||
        r.contains('blocked');
  }

  @override
  String toString() {
    final r = (reason != null && reason!.trim().isNotEmpty)
        ? ' — ${reason!.trim()}'
        : '';
    return 'YouTube rechazó la pista: $status$r (cliente: $client)';
  }
}

class _CachedStream {
  final String url;
  final String codecLabel;
  final String mimeType;
  final String author;
  final int bitrate;
  final double? loudnessDb;
  final Map<String, String> headers;
  final DateTime fetchedAt;

  _CachedStream(
    this.url,
    this.codecLabel,
    this.mimeType,
    this.author, {
    this.bitrate = 0,
    this.loudnessDb,
    Map<String, String>? headers,
  })  : headers = headers ?? const {'User-Agent': YoutubeService.visionOsUa},
        fetchedAt = DateTime.now();

  bool get isFresh => DateTime.now().difference(fetchedAt).inHours < 4;
  bool get isOpus => mimeType.contains('opus') || mimeType.contains('webm');
  bool get isHls => mimeType.contains('mpegURL');
}

class PlaylistFetchResult {
  final List<TrackItem> tracks;
  final int unavailableCount;
  final int duplicateCount;
  final int pagesFetched;
  final String? playlistTitle;
  final bool isIncremental;

  const PlaylistFetchResult({
    required this.tracks,
    required this.unavailableCount,
    required this.duplicateCount,
    required this.pagesFetched,
    this.playlistTitle,
    this.isIncremental = false,
  });
}

class _BrowseExtractStats {
  int unavailableCount = 0;
  int duplicateCount = 0;
  String? playlistTitle;
}

class YoutubeService {
  static const String visionOsUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/26.0 Safari/605.1.15';
  static const String androidVrUa =
      'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip';
  static const String iosProducerUa =
      'com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)';
  static const String iosUa =
      'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)';

  final YoutubeExplode _yt = YoutubeExplode();
  http.Client _http = http.Client();
  final Map<String, _CachedStream> _streamCache = {};

  void _resetHttpClient() {
    try {
      _http.close();
    } catch (_) {}
    _http = http.Client();
  }
  final Map<String, String> _preloadedFiles = {};
  final Set<String> _preloading = {};
  String? _visitorData;

  static const int _maxPreloadedFiles = 100;

  String? getPreloadedPath(String videoId) {
    final path = _preloadedFiles[videoId];
    if (path != null && File(path).existsSync()) return path;
    return null;
  }

  /// Checks both `offline_audio/` and `preload_audio/` on disk so downloaded or
  /// previously cached tracks always play from `AudioSource.file` with zero network,
  /// even across app restarts. Updates mtime for true disk-backed LRU retention.
  Future<({String path, bool isOffline})?> findLocalAudioPath(String videoId) async {
    if (!_validIdRegex.hasMatch(videoId)) return null;
    try {
      final supportDir = await getApplicationSupportDirectory();
      final offlineDir = Directory(p.join(supportDir.path, 'offline_audio'));
      for (final ext in const ['m4a', 'webm']) {
        final f = File(p.join(offlineDir.path, '$videoId.$ext'));
        if (await f.exists() && await f.length() > 4096) {
          return (path: f.path, isOffline: true);
        }
      }
    } catch (_) {}

    final mem = getPreloadedPath(videoId);
    if (mem != null) {
      try {
        await File(mem).setLastModified(DateTime.now());
      } catch (_) {}
      return (path: mem, isOffline: false);
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory(p.join(tempDir.path, 'preload_audio'));
      for (final ext in const ['m4a', 'webm']) {
        final f = File(p.join(cacheDir.path, '$videoId.$ext'));
        if (await f.exists() && await f.length() > 4096) {
          _preloadedFiles[videoId] = f.path;
          try {
            await f.setLastModified(DateTime.now());
          } catch (_) {}
          return (path: f.path, isOffline: false);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> clearPreloadCache() async {
    _preloadedFiles.clear();
    try {
      final dir = await getTemporaryDirectory();
      final cacheDir = Directory(p.join(dir.path, 'preload_audio'));
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  static final _validIdRegex = RegExp(r'^[a-zA-Z0-9_-]{6,20}$');

  String _safeVideoId(String videoId) {
    if (!_validIdRegex.hasMatch(videoId)) {
      throw ArgumentError('ID de video inválido');
    }
    return videoId;
  }

  Future<void> preloadAudioFile(String videoId) async {
    if (!_validIdRegex.hasMatch(videoId)) return;
    if (_preloadedFiles.containsKey(videoId) || _preloading.contains(videoId)) return;
    _preloading.add(videoId);
    try {
      final entry = await _resolveViaVisionOs(videoId);
      if (entry.mimeType.contains('mpegURL')) return; // Skip HLS
      final uri = Uri.tryParse(entry.url);
      if (uri == null || uri.scheme != 'https') return;
      final dir = await getTemporaryDirectory();
      final cacheDir = Directory(p.join(dir.path, 'preload_audio'));
      if (!await cacheDir.exists()) await cacheDir.create(recursive: true);

      final ext = entry.mimeType.contains('webm') ? 'webm' : 'm4a';
      final outFile = File(p.join(cacheDir.path, '$videoId.$ext'));
      if (!await outFile.exists() || await outFile.length() < 4096) {
        final partFile = File('${outFile.path}.part');
        IOSink? sink;
        try {
          final req = http.Request('GET', uri)
            ..headers.addAll(entry.headers);
          final resp = await _http.send(req).timeout(const Duration(seconds: 20));
          if (resp.statusCode >= 400) return;
          final expectedLen = resp.contentLength ?? 0;
          sink = partFile.openWrite();
          await resp.stream.pipe(sink);
          await sink.flush();
          await sink.close();
          sink = null;
          final actualLen = await partFile.length();
          if (actualLen < 4096 || (expectedLen > 0 && actualLen < expectedLen * 0.95)) {
            await partFile.delete();
            return;
          }
          await partFile.rename(outFile.path);
        } catch (_) {
          try {
            await sink?.close();
          } catch (_) {}
          if (await partFile.exists()) {
            try {
              await partFile.delete();
            } catch (_) {}
          }
          return;
        }
      }
      _preloadedFiles[videoId] = outFile.path;

      // Keep up to 100 preloaded files on disk (true mtime-based LRU eviction)
      // so the user's most-played tracks stream 0 bytes over 5G.
      try {
        final files = await cacheDir
            .list()
            .where((e) => e is File && !e.path.endsWith('.part'))
            .cast<File>()
            .toList();
        if (files.length > _maxPreloadedFiles) {
          final stats = <(File, DateTime)>[];
          for (final f in files) {
            try {
              stats.add((f, await f.lastModified()));
            } catch (_) {}
          }
          stats.sort((a, b) => a.$2.compareTo(b.$2));
          final excess = stats.length - _maxPreloadedFiles;
          for (var i = 0; i < excess; i++) {
            final victim = stats[i].$1;
            final victimName = p.basenameWithoutExtension(victim.path);
            _preloadedFiles.remove(victimName);
            try {
              await victim.delete();
            } catch (_) {}
          }
        }
      } catch (_) {}
    } catch (_) {
      // Best-effort preload
    } finally {
      _preloading.remove(videoId);
    }
  }

  Future<String> _getVisitorData() async {
    if (_visitorData != null && _visitorData!.isNotEmpty) return _visitorData!;
    final resp = await _http
        .get(
          Uri.parse('https://www.youtube.com/sw.js_data'),
          headers: {'User-Agent': visionOsUa},
        )
        .timeout(const Duration(seconds: 8));
    final match = RegExp(r'"(Cg[a-zA-Z0-9_%-]+)"').firstMatch(resp.body);
    _visitorData = match?.group(1) ?? '';
    return _visitorData!;
  }

  Future<_CachedStream> _resolveViaVisionOs(
    String videoId, {
    bool forceRefresh = false,
    bool preferAacOrHls = false,
    bool useAltClient = false,
  }) async {
    if (forceRefresh) {
      _streamCache.remove(videoId);
      _visitorData = null;
    }
    final cached = _streamCache[videoId];
    if (cached != null && cached.isFresh && !preferAacOrHls && !useAltClient) return cached;

    final clients = useAltClient
        ? const [
            'IOS_PRODUCER',
            'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
            'ANDROID_VR',
            'VISIONOS',
            'IOS',
            'ANDROID',
          ]
        : const [
            'VISIONOS',
            'ANDROID_VR',
            'IOS_PRODUCER',
            'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
            'IOS',
            'ANDROID',
          ];

    YoutubeStreamRejectedException? lastRejection;
    Object? lastNetworkErr;
    Object? lastOtherErr;
    _CachedStream? bestFallback;
    for (var attempt = 0; attempt < clients.length; attempt++) {
      final profile = clients[attempt];
      try {
        final entry = await _resolveOnce(
          videoId,
          preferAacOrHls: preferAacOrHls,
          clientProfile: profile,
        );
        // On Android, prefer AAC-LC (mp4a) so ExoPlayer can route audio through
        // the low-power hardware DSP (compressed_offload) instead of software
        // Opus decoding on the CPU.
        final preferAac = preferAacOrHls || Platform.isAndroid;
        // IOS_PRODUCER serves poToken-free AAC/HLS for madeForKids tracks where
        // VISIONOS/ANDROID_VR return UNPLAYABLE and IOS/ANDROID Opus 403.
        if (preferAacOrHls ||
            (preferAac && !entry.isOpus && !entry.isHls) ||
            (!preferAac && entry.isOpus) ||
            profile == 'IOS_PRODUCER') {
          _streamCache[videoId] = entry;
          return entry;
        }
        // Keep highest-bitrate non-HLS fallback while searching remaining clients.
        if (bestFallback == null ||
            (!entry.isHls && (bestFallback.isHls || entry.bitrate > bestFallback.bitrate))) {
          bestFallback = entry;
        }
      } on YoutubeStreamRejectedException catch (e) {
        // Prefer preserving an explicit AGE_CHECK_REQUIRED / LOGIN_REQUIRED rejection
        // over a generic client-deprecation ERROR.
        if (lastRejection == null ||
            e.isAgeOrLoginBlocked ||
            !lastRejection.isAgeOrLoginBlocked) {
          lastRejection = e;
        }
        _visitorData = null;
      } on SocketException catch (e) {
        lastNetworkErr = e;
        _visitorData = null;
        if (attempt < clients.length - 1) {
          await Future.delayed(Duration(milliseconds: 450 * (attempt + 1)));
        }
      } on TimeoutException catch (e) {
        lastNetworkErr = e;
        _visitorData = null;
        if (attempt < clients.length - 1) {
          await Future.delayed(Duration(milliseconds: 450 * (attempt + 1)));
        }
      } on http.ClientException catch (e) {
        lastNetworkErr = e;
        _visitorData = null;
        if (attempt < clients.length - 1) {
          await Future.delayed(Duration(milliseconds: 450 * (attempt + 1)));
        }
      } catch (e) {
        lastOtherErr = e;
        _visitorData = null;
        if (attempt < clients.length - 1) {
          await Future.delayed(Duration(milliseconds: 450 * (attempt + 1)));
        }
      }
    }
    if (bestFallback != null) {
      _streamCache[videoId] = bestFallback;
      return bestFallback;
    }
    if (lastRejection != null) {
      debugPrint('[CARLITOS_YT] all clients rejected $videoId -> $lastRejection');
      throw lastRejection;
    }
    if (lastNetworkErr != null) {
      throw Exception('Red inestable: $lastNetworkErr');
    }
    throw Exception('Error al resolver stream: $lastOtherErr');
  }

  Future<_CachedStream> _resolveOnce(
    String videoId, {
    bool preferAacOrHls = false,
    String clientProfile = 'VISIONOS',
  }) async {
    final vdata = await _getVisitorData();

    late final Map<String, dynamic> clientCtx;
    late final String clientUa;
    late final String clientNameId;
    late final String clientVer;

    switch (clientProfile) {
      case 'ANDROID_VR':
        clientUa = androidVrUa;
        clientNameId = '28';
        clientVer = '1.60.19';
        clientCtx = {
          'clientName': 'ANDROID_VR',
          'clientVersion': clientVer,
          'deviceMake': 'Oculus',
          'deviceModel': 'Quest 3',
          'androidSdkVersion': 32,
          'userAgent': clientUa,
          'osName': 'Android',
          'osVersion': '12L',
          'hl': 'en',
          'visitorData': vdata,
        };
      case 'IOS_PRODUCER':
        clientUa = iosProducerUa;
        clientNameId = '92';
        clientVer = '0.147.945';
        clientCtx = {
          'clientName': 'IOS_PRODUCER',
          'clientVersion': clientVer,
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'userAgent': clientUa,
          'osName': 'iPhone',
          'osVersion': '18.3.2.22D82',
          'hl': 'en',
          'visitorData': vdata,
        };
      case 'TVHTML5_SIMPLY_EMBEDDED_PLAYER':
        clientUa = 'Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version';
        clientNameId = '85';
        clientVer = '2.0';
        clientCtx = {
          'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
          'clientVersion': clientVer,
          'hl': 'en',
          'visitorData': vdata,
        };
      case 'ANDROID':
        clientUa =
            'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip';
        clientNameId = '3';
        clientVer = '20.10.38';
        clientCtx = {
          'clientName': 'ANDROID',
          'clientVersion': clientVer,
          'androidSdkVersion': 34,
          'userAgent': clientUa,
          'osName': 'Android',
          'osVersion': '14',
          'hl': 'en',
          'visitorData': vdata,
        };
      case 'IOS':
        clientUa = iosUa;
        clientNameId = '5';
        clientVer = '20.10.4';
        clientCtx = {
          'clientName': 'IOS',
          'clientVersion': clientVer,
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'userAgent': clientUa,
          'osName': 'iPhone',
          'osVersion': '18.3.2.22D82',
          'hl': 'en',
          'visitorData': vdata,
        };
      default:
        clientUa = visionOsUa;
        clientNameId = '101';
        clientVer = '1.02';
        clientCtx = {
          'clientName': 'VISIONOS',
          'clientVersion': clientVer,
          'deviceMake': 'Apple',
          'deviceModel': 'RealityDevice17,1',
          'userAgent': clientUa,
          'osName': 'visionOS',
          'osVersion': '26.5.23O471',
          'hl': 'en',
          'visitorData': vdata,
        };
    }

    final contextMap = <String, dynamic>{'client': clientCtx};
    if (clientProfile == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER') {
      contextMap['thirdParty'] = const {'embedUrl': 'https://www.youtube.com/'};
    }

    final body = jsonEncode({
      'videoId': videoId,
      'context': contextMap,
      'contentCheckOk': true,
      'racyCheckOk': true,
    });

    final resp = await _http
        .post(
          Uri.parse('https://www.youtube.com/youtubei/v1/player?prettyPrint=false'),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': clientUa,
            'X-YouTube-Client-Name': clientNameId,
            'X-YouTube-Client-Version': clientVer,
            'X-Goog-Visitor-Id': vdata,
            'Origin': 'https://www.youtube.com',
            'Referer': 'https://www.youtube.com/',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) {
      throw Exception('InnerTube HTTP ${resp.statusCode}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final playability = data['playabilityStatus'] as Map<String, dynamic>?;
    final status = playability?['status'];
    final reason = playability?['reason'];
    final author = ((data['videoDetails'] as Map<String, dynamic>?)?['author'] as String? ?? '')
        .replaceAll(' - Topic', '')
        .trim();
    final streaming = data['streamingData'] as Map<String, dynamic>?;
    if (streaming == null) {
      debugPrint(
        '[CARLITOS_YT] REJECTED videoId=$videoId client=$clientProfile status=$status reason=$reason streaming=null',
      );
      throw YoutubeStreamRejectedException(
        videoId: videoId,
        client: clientProfile,
        status: '${status ?? 'UNKNOWN'}',
        reason: reason?.toString(),
      );
    }

    final adaptive = (streaming['adaptiveFormats'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final progressive = (streaming['formats'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    final audioFormats = adaptive
        .where((f) =>
            f['url'] is String &&
            (f['mimeType'] as String? ?? '').startsWith('audio/'))
        .toList();
    final cipherAudioCount = adaptive
        .where((f) =>
            (f['signatureCipher'] is String || f['cipher'] is String) &&
            (f['mimeType'] as String? ?? '').startsWith('audio/'))
        .length;
    debugPrint(
      '[CARLITOS_YT] videoId=$videoId client=$clientProfile status=$status '
      'directAudio=${audioFormats.length} cipherAudio=$cipherAudioCount',
    );

    Map<String, dynamic>? chosen;
    final preferAac = preferAacOrHls || Platform.isAndroid;
    if (audioFormats.isNotEmpty) {
      if (preferAac) {
        final aac = audioFormats
            .where((f) => (f['mimeType'] as String).contains('mp4'))
            .toList();
        final pool = aac.isNotEmpty ? aac : audioFormats;
        pool.sort((a, b) => ((b['bitrate'] as num?) ?? 0)
            .compareTo((a['bitrate'] as num?) ?? 0));
        chosen = pool.first;
      } else {
        // Desktop: prefer Opus (webm) or highest bitrate AAC (m4a)
        final opus = audioFormats
            .where((f) => (f['mimeType'] as String).contains('opus'))
            .toList();
        final pool = opus.isNotEmpty ? opus : audioFormats;
        pool.sort((a, b) => ((b['bitrate'] as num?) ?? 0)
            .compareTo((a['bitrate'] as num?) ?? 0));
        chosen = pool.first;
      }
    } else if (progressive.any((f) => f['url'] is String)) {
      final progPool = progressive.where((f) => f['url'] is String).toList()
        ..sort((a, b) => ((b['bitrate'] as num?) ?? 0)
            .compareTo((a['bitrate'] as num?) ?? 0));
      chosen = progPool.first;
    }

    if (preferAacOrHls) {
      final hls = streaming['hlsManifestUrl'] as String?;
      if (hls != null && hls.isNotEmpty && chosen == null) {
        return _CachedStream(
          hls,
          'HLS AUDIO',
          'application/x-mpegURL',
          author,
          headers: {
            'User-Agent': clientUa,
            'Origin': 'https://www.youtube.com',
            'Referer': 'https://www.youtube.com/',
          },
        );
      }
    }

    if (chosen != null) {
      final mime = chosen['mimeType'] as String? ?? 'audio/mp4';
      final itag = chosen['itag'];
      final bitrate = (chosen['bitrate'] as num?)?.toInt() ?? 0;
      debugPrint(
        '[CARLITOS_YT] chosen videoId=$videoId client=$clientProfile '
        'itag=$itag mime=$mime ua=$clientUa',
      );
      final kbps = ((bitrate > 0 ? bitrate : 128000) / 1000).round();
      final isOpus = mime.contains('opus') || mime.contains('webm');
      final label = '${isOpus ? "OPUS" : "AAC"} $kbps';
      final audioCfg =
          (data['playerConfig'] as Map<String, dynamic>?)?['audioConfig']
              as Map<String, dynamic>?;
      final perceptual = (audioCfg?['perceptualLoudnessDb'] as num?)?.toDouble();
      final targetLkfs = (audioCfg?['loudnessTargetLkfs'] as num?)?.toDouble() ?? -14.0;
      final loudnessDb = (chosen['loudnessDb'] as num?)?.toDouble() ??
          (perceptual != null ? perceptual - targetLkfs : null);
      final streamHeaders = <String, String>{
        'User-Agent': clientUa,
        'Origin': 'https://www.youtube.com',
        'Referer': 'https://www.youtube.com/',
      };
      return _CachedStream(
        chosen['url'] as String,
        label,
        mime,
        author,
        bitrate: bitrate,
        loudnessDb: loudnessDb,
        headers: streamHeaders,
      );
    }

    final hls = streaming['hlsManifestUrl'] as String?;
    if (hls != null && hls.isNotEmpty) {
      return _CachedStream(
        hls,
        'HLS AUDIO',
        'application/x-mpegURL',
        author,
        headers: {
          'User-Agent': clientUa,
          'Origin': 'https://www.youtube.com',
          'Referer': 'https://www.youtube.com/',
        },
      );
    }

    debugPrint(
      '[CARLITOS_YT] REJECTED videoId=$videoId client=$clientProfile status=$status reason=$reason no_playable_format',
    );
    throw YoutubeStreamRejectedException(
      videoId: videoId,
      client: clientProfile,
      status: '${status ?? 'NO_AUDIO_FORMAT'}',
      reason: reason?.toString() ?? 'Sin formato de audio reproducible',
    );
  }

  Future<ResolvedAudioStream> getAudioStream(
    String videoId, {
    bool forceRefresh = false,
    bool preferAacOrHls = false,
    bool useAltClient = false,
  }) async {
    final entry = await _resolveViaVisionOs(
      videoId,
      forceRefresh: forceRefresh,
      preferAacOrHls: preferAacOrHls,
      useAltClient: useAltClient,
    );
    return (
      url: entry.url,
      codec: entry.codecLabel,
      author: entry.author,
      loudnessDb: entry.loudnessDb,
      headers: entry.headers,
    );
  }

  /// Searches InnerTube for an equivalent unblocked audio track when the primary
  /// `videoId` is rejected by YouTube with `AGE_CHECK_REQUIRED` / `LOGIN_REQUIRED`.
  Future<ResolvedAudioStream?> resolveAlternativeStreamForBlockedTrack({
    required String blockedVideoId,
    required String title,
    required String artist,
    int targetDurationSec = 0,
  }) async {
    final cleanTitle = title.trim();
    final cleanArtist = artist.replaceAll(' - Topic', '').trim();
    if (cleanTitle.isEmpty) return null;

    final query = cleanArtist.isNotEmpty
        ? '$cleanTitle $cleanArtist audio'
        : '$cleanTitle audio';
    debugPrint(
      '[CARLITOS_YT] searching age-gate alternative for $blockedVideoId query="$query"',
    );
    try {
      final candidates = await searchMusicTracks(query);
      var tried = 0;
      for (final cand in candidates) {
        if (cand.videoId == blockedVideoId) continue;
        if (targetDurationSec > 0 &&
            cand.durationSeconds > 0 &&
            (cand.durationSeconds - targetDurationSec).abs() > 45) {
          continue;
        }
        tried++;
        try {
          final entry = await _resolveViaVisionOs(cand.videoId);
          _streamCache[blockedVideoId] = entry;
          debugPrint(
            '[CARLITOS_YT] age-gate bypass OK: $blockedVideoId -> ${cand.videoId} ("${cand.title}")',
          );
          return (
            url: entry.url,
            codec: entry.codecLabel,
            author: entry.author,
            loudnessDb: entry.loudnessDb,
            headers: entry.headers,
          );
        } catch (e) {
          debugPrint(
            '[CARLITOS_YT] age-gate candidate ${cand.videoId} failed: $e',
          );
        }
        if (tried >= 3) break;
      }
    } catch (e) {
      debugPrint('[CARLITOS_YT] age-gate alternative search error: $e');
    }
    return null;
  }

  Future<void> prefetch(String videoId) async {
    try {
      await _resolveViaVisionOs(videoId);
    } catch (_) {
      // Best-effort prefetch
    }
  }

  static const _knockoffReplacements = <String, ({String id, String title, String artist, int dur})>{
    '0shyscsygEM': (id: 'CVxMTl6cUSE', title: 'Gangnam Style (강남스타일)', artist: 'PSY', dur: 219),
    '9bZkp7q19f0': (id: 'CVxMTl6cUSE', title: 'Gangnam Style (강남스타일)', artist: 'PSY', dur: 219),
    'qMCoV-BAYRQ': (id: '8dTmPIBNG4M', title: "Don't Stop The Party", artist: 'Pitbull ft. TJR', dur: 206),
    'i0vFid2tKbI': (id: '8dTmPIBNG4M', title: "Don't Stop The Party", artist: 'Pitbull ft. TJR', dur: 206),
    '6wSZgOmBWhU': (id: 'NAHO25MmpYc', title: 'Billionaire (feat. Bruno Mars)', artist: 'Travie McCoy ft. Bruno Mars', dur: 211),
    '8aRor905cCw': (id: 'NAHO25MmpYc', title: 'Billionaire (feat. Bruno Mars)', artist: 'Travie McCoy ft. Bruno Mars', dur: 211),
    '0b8qubOtLI8': (id: 'Y7n5JX0zxSw', title: 'Gentleman', artist: 'PSY', dur: 194),
    'DxBm-P9f0k0': (id: 'Y7n5JX0zxSw', title: 'Gentleman', artist: 'PSY', dur: 194),
    'UFTcbKqfDio': (id: 'UMaCueVOCM4', title: 'Rain Over Me', artist: 'Pitbull ft. Marc Anthony', dur: 231),
    'SmM0653YvXU': (id: 'UMaCueVOCM4', title: 'Rain Over Me', artist: 'Pitbull ft. Marc Anthony', dur: 231),
    'SxheNZc0ITk': (id: 'C75J03JXz24', title: "Don't Stop The Music", artist: 'Rihanna', dur: 267),
    'yd8jh9QYfEs': (id: 'C75J03JXz24', title: "Don't Stop The Music", artist: 'Rihanna', dur: 267),
    'QPxKoHetg9o': (id: 'nwsewSMWIas', title: 'Mr. Saxobeat', artist: 'Alexandra Stan', dur: 195),
    'NJT0TgmukqY': (id: 'e3atZ1OXfHU', title: 'I Need Your Love', artist: 'Calvin Harris ft. Ellie Goulding', dur: 235),
    'AtKZKl7Bgu0': (id: 'e3atZ1OXfHU', title: 'I Need Your Love', artist: 'Calvin Harris ft. Ellie Goulding', dur: 235),
    'C7VIdZWVFaQ': (id: 'zhyVUMUKGBE', title: 'Ayudar a Twilight a Ganar la Corona (Español Latino)', artist: 'MLP Equestria Girls', dur: 173),
    'CXsZS1C20vU': (id: 't7_wKm0DeCs', title: 'Hey Baby (Drop It To The Floor)', artist: 'Pitbull ft. T-Pain', dur: 234),
    'LefQdEMJP1I': (id: 't7_wKm0DeCs', title: 'Hey Baby (Drop It To The Floor)', artist: 'Pitbull ft. T-Pain', dur: 234),
    'ZHPYjql0M48': (id: '8OO1pOqRJkA', title: 'Rabiosa (Spanish Version)', artist: 'Shakira ft. El Cata', dur: 174),
    'gqdFnKcmOHk': (id: '8OO1pOqRJkA', title: 'Rabiosa (Spanish Version)', artist: 'Shakira ft. El Cata', dur: 174),
    'YsFE301fbdQ': (id: 'T7lOP8v1ZCc', title: 'Ao to Kirameki (アオとキラメキ)', artist: 'スピラ・スピカ', dur: 235),
    'P3bXEiKlSR4': (id: 'T7lOP8v1ZCc', title: 'Ao to Kirameki (アオとキラメキ)', artist: 'スピラ・スピカ', dur: 235),
  };
  static const _knockoffRemovals = <String>{
    's_DrhETBL_A',
    '16-jiyliWAA',
    'iYv8Zi_AfwA',
    'KSSUz74JHTg',
  };

  String extractPlaylistId(String raw) => _extractPlaylistId(raw);

  Future<PlaylistFetchResult> fetchPlaylistTracks(
    String playlistIdOrUrl, {
    int maxPages = 40,
    Set<String> knownIds = const {},
    bool stopOnKnownBlock = false,
  }) async {
    final id = _extractPlaylistId(playlistIdOrUrl);
    final innerTubeResult = await _fetchPlaylistViaInnerTube(
      id,
      maxPages: maxPages,
      knownIds: knownIds,
      stopOnKnownBlock: stopOnKnownBlock,
    );
    if (innerTubeResult.tracks.isNotEmpty || innerTubeResult.isIncremental) {
      return innerTubeResult;
    }

    // Fallback to youtube_explode_dart for legacy playlist formats
    final videos = await _yt.playlists.getVideos(id).toList();
    final list = <TrackItem>[];
    final seenVideoIds = <String>{};
    var unavailableCount = 0;
    var duplicateCount = 0;
    for (var i = 0; i < videos.length; i++) {
      final v = videos[i];
      if (_isUnavailableTitle(v.title)) {
        unavailableCount++;
        continue;
      }
      final normalized = _normalizeFetchedTrack(
        videoId: v.id.value,
        title: v.title,
        artist: v.author,
        durationSeconds: v.duration?.inSeconds ?? 0,
        thumbnailUrl: v.thumbnails.mediumResUrl,
        position: list.length,
      );
      if (normalized == null) continue;
      if (!seenVideoIds.add(normalized.videoId)) {
        duplicateCount++;
        continue;
      }
      list.add(normalized);
    }
    return PlaylistFetchResult(
      tracks: list,
      unavailableCount: unavailableCount,
      duplicateCount: duplicateCount,
      pagesFetched: 1,
    );
  }

  static bool _isUnavailableTitle(String rawTitle) {
    final lower = rawTitle.trim().toLowerCase();
    if (lower.isEmpty) return true;
    return lower == '[deleted video]' ||
        lower == '[private video]' ||
        lower == 'deleted video' ||
        lower == 'private video' ||
        lower == '[video eliminado]' ||
        lower == '[video privado]' ||
        lower == 'video eliminado' ||
        lower == 'video privado' ||
        lower == '[unavailable video]';
  }

  TrackItem? _normalizeFetchedTrack({
    required String videoId,
    required String title,
    required String artist,
    required int durationSeconds,
    required String thumbnailUrl,
    required int position,
  }) {
    if (_knockoffRemovals.contains(videoId)) return null;
    final rep = _knockoffReplacements[videoId];
    if (rep != null) {
      return TrackItem(
        videoId: rep.id,
        title: rep.title,
        artist: rep.artist,
        durationSeconds: rep.dur,
        thumbnailUrl: 'https://i.ytimg.com/vi/${rep.id}/hqdefault.jpg',
        position: position,
      );
    }
    return TrackItem(
      videoId: videoId,
      title: title,
      artist: artist,
      durationSeconds: durationSeconds,
      thumbnailUrl: thumbnailUrl.isNotEmpty
          ? thumbnailUrl
          : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      position: position,
    );
  }

  Future<PlaylistFetchResult> _fetchPlaylistViaInnerTube(
    String playlistId, {
    int maxPages = 40,
    Set<String> knownIds = const {},
    bool stopOnKnownBlock = false,
  }) async {
    final browseId = playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
    const ctx = {
      'client': {'clientName': 'WEB', 'clientVersion': '2.20250101.00.00'},
    };
    final list = <TrackItem>[];
    final seenVideoIds = <String>{};
    final seenTokens = <String>{};
    final stats = _BrowseExtractStats();

    Map<String, dynamic> data = await _postBrowse({
      'context': ctx,
      'browseId': browseId,
    });

    var pagesFetched = 0;
    var isIncremental = false;
    for (var page = 0; page < maxPages; page++) {
      pagesFetched++;
      final pageStartIdx = list.length;
      final tokens = <String>[];
      _extractBrowseNodes(data, list, seenVideoIds, tokens, stats);

      if (stopOnKnownBlock && knownIds.isNotEmpty && list.length > pageStartIdx) {
        final pageTracks = list.sublist(pageStartIdx);
        var trailingKnown = 0;
        for (var i = pageTracks.length - 1; i >= 0; i--) {
          if (knownIds.contains(pageTracks[i].videoId)) {
            trailingKnown++;
          } else {
            break;
          }
        }
        final knownOnPage = pageTracks.where((t) => knownIds.contains(t.videoId)).length;
        if (trailingKnown >= 15 ||
            (page >= 1 && knownOnPage / pageTracks.length >= 0.85)) {
          isIncremental = true;
          break;
        }
      }

      final nextToken = tokens.firstWhere(
        (tok) => !seenTokens.contains(tok),
        orElse: () => '',
      );
      if (nextToken.isEmpty) break;
      seenTokens.add(nextToken);
      data = await _postBrowse({
        'context': ctx,
        'continuation': nextToken,
      });
    }

    var pos = 0;
    final resultTracks = isIncremental
        ? [
            for (final t in list)
              if (!knownIds.contains(t.videoId)) t.copyWith(position: pos++),
          ]
        : list;

    debugPrint(
      '[CARLITOS_SYNC] InnerTube pages=$pagesFetched incremental=$isIncremental '
      'tracks=${resultTracks.length} unavailable=${stats.unavailableCount} duplicates=${stats.duplicateCount}',
    );
    final sample = resultTracks
        .take(3)
        .map((t) => '${t.title} (${t.videoId})=${t.durationSeconds}s [${t.formattedDuration}]')
        .join(' | ');
    debugPrint('[CARLITOS_SYNC] sample(3): $sample');
    return PlaylistFetchResult(
      tracks: resultTracks,
      unavailableCount: stats.unavailableCount,
      duplicateCount: stats.duplicateCount,
      pagesFetched: pagesFetched,
      playlistTitle: stats.playlistTitle,
      isIncremental: isIncremental,
    );
  }

  Future<Map<String, dynamic>> _postBrowse(Map<String, dynamic> body) async {
    const retryBackoffsMs = [500, 1500, 3000];
    final uri = Uri.parse(
      'https://www.youtube.com/youtubei/v1/browse?prettyPrint=false',
    );
    final payload = jsonEncode(body);

    Object? lastError;
    for (var attempt = 0; attempt <= retryBackoffsMs.length; attempt++) {
      try {
        final resp = await _http
            .post(
              uri,
              headers: const {
                'Content-Type': 'application/json',
                'User-Agent': 'Mozilla/5.0',
              },
              body: payload,
            )
            .timeout(const Duration(seconds: 20));
        if (resp.statusCode != 200) {
          throw Exception('YouTube devolvió HTTP ${resp.statusCode}');
        }
        return jsonDecode(resp.body) as Map<String, dynamic>;
      } on http.ClientException catch (e) {
        lastError = e;
      } on SocketException catch (e) {
        lastError = e;
      } on TimeoutException catch (e) {
        lastError = e;
      } on HttpException catch (e) {
        lastError = e;
      } on HandshakeException catch (e) {
        lastError = e;
      }

      if (attempt < retryBackoffsMs.length) {
        final delayMs = retryBackoffsMs[attempt];
        debugPrint(
          '[CARLITOS_SYNC] /youtubei/v1/browse retry ${attempt + 1}/${retryBackoffsMs.length} '
          'in ${delayMs}ms (resetting http.Client): $lastError',
        );
        _resetHttpClient();
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
    throw lastError ?? Exception('Error de red en /youtubei/v1/browse');
  }

  int _parseLengthSeconds(
    dynamic rawLengthSeconds,
    dynamic rawLengthText,
    dynamic fallbackOverlayNode,
  ) {
    // 1. lengthSeconds (int or numeric String)
    if (rawLengthSeconds is int && rawLengthSeconds > 0) {
      return rawLengthSeconds;
    }
    if (rawLengthSeconds is String) {
      final parsedInt = int.tryParse(rawLengthSeconds.trim()) ?? 0;
      if (parsedInt > 0) return parsedInt;
    }

    // 2. lengthText['simpleText'] and 3. lengthText['runs'][0]['text'] / joined
    if (rawLengthText is Map) {
      final simple = rawLengthText['simpleText'] as String?;
      if (simple != null) {
        final parsed = _parseDurationStr(simple);
        if (parsed > 0) return parsed;
      }
      final runs = rawLengthText['runs'] as List?;
      if (runs != null && runs.isNotEmpty) {
        final firstText = (runs.first as Map?)?['text'] as String? ?? '';
        final parsedFirst = _parseDurationStr(firstText);
        if (parsedFirst > 0) return parsedFirst;
        final joined = runs.map((e) => (e as Map?)?['text'] ?? '').join();
        final parsedJoined = _parseDurationStr(joined);
        if (parsedJoined > 0) return parsedJoined;
      }
    } else if (rawLengthText is String) {
      final parsed = _parseDurationStr(rawLengthText);
      if (parsed > 0) return parsed;
    }

    // 4. Thumbnail badge / overlay text fallback (used by lockupViewModel)
    return _extractDurationFromNode(fallbackOverlayNode);
  }

  int _extractDurationFromNode(dynamic node) {
    if (node is Map) {
      if (node.containsKey('thumbnailBadgeViewModel')) {
        final txt = (node['thumbnailBadgeViewModel'] as Map?)?['text'] as String?;
        if (txt != null) {
          final parsed = _parseDurationStr(txt);
          if (parsed > 0) return parsed;
        }
      }
      if (node.containsKey('text') && node['text'] is String) {
        final parsed = _parseDurationStr(node['text'] as String);
        if (parsed > 0) return parsed;
      }
      for (final v in node.values) {
        final found = _extractDurationFromNode(v);
        if (found > 0) return found;
      }
    } else if (node is List) {
      for (final v in node) {
        final found = _extractDurationFromNode(v);
        if (found > 0) return found;
      }
    }
    return 0;
  }

  String _extractTextField(dynamic field) {
    if (field is String) return field;
    if (field is Map) {
      final simple = field['simpleText'] as String?;
      if (simple != null && simple.isNotEmpty) return simple;
      final content = field['content'] as String?;
      if (content != null && content.isNotEmpty) return content;
      final runs = field['runs'] as List?;
      if (runs != null) {
        return runs.map((e) => (e as Map)['text'] ?? '').join();
      }
    }
    return '';
  }

  void _extractBrowseNodes(
    dynamic node,
    List<TrackItem> out,
    Set<String> seenVideoIds,
    List<String> tokens,
    _BrowseExtractStats stats,
  ) {
    if (node is Map) {
      if (stats.playlistTitle == null) {
        if (node.containsKey('pageHeaderViewModel')) {
          final t = _extractTextField(
            ((node['pageHeaderViewModel'] as Map?)?['title'] as Map?)?['dynamicTextViewModel']?['text'],
          ).trim();
          if (t.isNotEmpty) stats.playlistTitle = t;
        } else if (node.containsKey('playlistHeaderRenderer')) {
          final t = _extractTextField((node['playlistHeaderRenderer'] as Map?)?['title']).trim();
          if (t.isNotEmpty) stats.playlistTitle = t;
        }
      }
      if (node.containsKey('lockupViewModel')) {
        final vm = node['lockupViewModel'] as Map?;
        final vid = vm?['contentId'] as String?;
        final meta = (vm?['metadata'] as Map?)?['lockupMetadataViewModel'] as Map?;
        final title = (meta?['title'] as Map?)?['content'] as String? ?? '';
        var artist = '';
        final rows = ((meta?['metadata'] as Map?)?['contentMetadataViewModel']
            as Map?)?['metadataRows'] as List?;
        if (rows != null && rows.isNotEmpty) {
          final parts = (rows.first as Map?)?['metadataParts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            artist = ((parts.first as Map?)?['text'] as Map?)?['content'] as String? ?? '';
          }
        }
        final dur = _parseLengthSeconds(
          vm?['lengthSeconds'],
          vm?['lengthText'],
          vm?['contentImage'],
        );
        if (vid == null || !_validIdRegex.hasMatch(vid) || _isUnavailableTitle(title)) {
          stats.unavailableCount++;
        } else {
          final item = _normalizeFetchedTrack(
            videoId: vid,
            title: title,
            artist: artist,
            durationSeconds: dur,
            thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            position: out.length,
          );
          if (item != null) {
            if (seenVideoIds.add(item.videoId)) {
              out.add(item);
            } else {
              stats.duplicateCount++;
            }
          }
        }
      } else if (node.containsKey('playlistVideoRenderer')) {
        final r = node['playlistVideoRenderer'] as Map?;
        final vid = r?['videoId'] as String?;
        final isPlayable = r?['isPlayable'] as bool? ?? true;
        final title = _extractTextField(r?['title']);
        final artist = _extractTextField(r?['shortBylineText']);
        final dur = _parseLengthSeconds(
          r?['lengthSeconds'],
          r?['lengthText'],
          r?['thumbnailOverlays'],
        );
        if (!isPlayable ||
            vid == null ||
            !_validIdRegex.hasMatch(vid) ||
            _isUnavailableTitle(title)) {
          stats.unavailableCount++;
        } else {
          final item = _normalizeFetchedTrack(
            videoId: vid,
            title: title,
            artist: artist,
            durationSeconds: dur,
            thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            position: out.length,
          );
          if (item != null) {
            if (seenVideoIds.add(item.videoId)) {
              out.add(item);
            } else {
              stats.duplicateCount++;
            }
          }
        }
      }
      if (node.containsKey('continuationCommand')) {
        final tok = (node['continuationCommand'] as Map?)?['token'] as String?;
        if (tok != null && tok.isNotEmpty && !tokens.contains(tok)) {
          tokens.add(tok);
        }
      }
      for (final v in node.values) {
        _extractBrowseNodes(v, out, seenVideoIds, tokens, stats);
      }
    } else if (node is List) {
      for (final v in node) {
        _extractBrowseNodes(v, out, seenVideoIds, tokens, stats);
      }
    }
  }

  Future<String> downloadForOffline(TrackItem track) async {
    final safeId = _safeVideoId(track.videoId);
    final dir = await getApplicationSupportDirectory();
    final audioDir = Directory(p.join(dir.path, 'offline_audio'));
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }

    final entry = await _resolveViaVisionOs(safeId);
    final uri = Uri.tryParse(entry.url);
    if (uri == null || uri.scheme != 'https') {
      throw Exception('URL de audio insegura');
    }
    final ext = entry.mimeType.contains('webm') ? 'webm' : 'm4a';
    final outFile = File(p.join(audioDir.path, '$safeId.$ext'));
    if (await outFile.exists() && await outFile.length() > 4096) {
      return outFile.path;
    }

    final partFile = File('${outFile.path}.part');
    IOSink? sink;
    try {
      final req = http.Request('GET', uri)
        ..headers.addAll(entry.headers);
      final resp = await _http.send(req).timeout(const Duration(seconds: 30));
      if (resp.statusCode >= 400) {
        throw Exception('Descarga falló (HTTP ${resp.statusCode})');
      }
      final expectedLen = resp.contentLength ?? 0;
      sink = partFile.openWrite();
      await resp.stream.pipe(sink);
      await sink.flush();
      await sink.close();
      sink = null;
      final actualLen = await partFile.length();
      if (actualLen < 4096 || (expectedLen > 0 && actualLen < expectedLen * 0.95)) {
        await partFile.delete();
        throw Exception('Archivo incompleto ($actualLen bytes)');
      }
      if (await outFile.exists()) await outFile.delete();
      await partFile.rename(outFile.path);
      return outFile.path;
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  String _extractPlaylistId(String input) {
    final match = RegExp(r'[?&]list=([a-zA-Z0-9_-]+)').firstMatch(input);
    if (match != null) return match.group(1)!;
    return input.trim();
  }

  /// Free YouTube Music song search (0 Data API quota units) via InnerTube WEB_REMIX.
  /// Also resolves direct YouTube/YTM URLs if pasted in the search bar.
  Future<List<TrackItem>> searchMusicTracks(String rawQuery) async {
    final q = rawQuery.trim();
    if (q.isEmpty) return const [];

    // Direct URL or 11-char videoId detection
    final urlMatch = RegExp(r'(?:v=|youtu\.be/|shorts/)([a-zA-Z0-9_-]{11})').firstMatch(q);
    final directId = urlMatch?.group(1) ??
        (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(q) ? q : null);
    if (directId != null) {
      try {
        final oe = await _http
            .get(Uri.parse(
                'https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=$directId&format=json'))
            .timeout(const Duration(seconds: 6));
        if (oe.statusCode == 200) {
          final m = jsonDecode(oe.body) as Map<String, dynamic>;
          return [
            TrackItem(
              videoId: directId,
              title: (m['title'] as String?) ?? 'YouTube Track',
              artist: ((m['author_name'] as String?) ?? '')
                  .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), ''),
              durationSeconds: 0,
              thumbnailUrl: 'https://i.ytimg.com/vi/$directId/hqdefault.jpg',
              position: 0,
            ),
          ];
        }
      } catch (_) {}
    }

    final resp = await _http
        .post(
          Uri.parse('https://music.youtube.com/youtubei/v1/search?prettyPrint=false'),
          headers: const {
            'Content-Type': 'application/json',
            'User-Agent': 'Mozilla/5.0',
            'Origin': 'https://music.youtube.com',
          },
          body: jsonEncode({
            'context': {
              'client': {
                'clientName': 'WEB_REMIX',
                'clientVersion': '1.20250101.01.00',
                'hl': 'es',
              },
            },
            'query': q,
            'params': 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV',
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (resp.statusCode != 200) {
      throw Exception('Error buscando en YouTube Music (HTTP ${resp.statusCode})');
    }

    final data = jsonDecode(resp.body);
    final results = <TrackItem>[];
    final seen = <String>{};
    _extractYtmSearchResults(data, results, seen);
    return results;
  }

  void _extractYtmSearchResults(
    dynamic node,
    List<TrackItem> out,
    Set<String> seen,
  ) {
    if (out.length >= 20) return;
    if (node is Map) {
      if (node.containsKey('musicResponsiveListItemRenderer')) {
        final r = node['musicResponsiveListItemRenderer'] as Map?;
        final vid = (r?['playlistItemData'] as Map?)?['videoId'] as String?;
        final cols = r?['flexColumns'] as List?;
        if (vid != null && _validIdRegex.hasMatch(vid) && !seen.contains(vid) && cols != null && cols.isNotEmpty) {
          final titleRuns = ((cols[0] as Map)['musicResponsiveListItemFlexColumnRenderer'] as Map?)?['text']?['runs'] as List?;
          final title = titleRuns?.map((e) => (e as Map)['text'] ?? '').join().trim() ?? '';
          var artist = '';
          var durSec = 0;
          if (cols.length > 1) {
            final subRuns = ((cols[1] as Map)['musicResponsiveListItemFlexColumnRenderer'] as Map?)?['text']?['runs'] as List?;
            if (subRuns != null) {
              final subText = subRuns.map((e) => (e as Map)['text'] ?? '').join();
              final parts = subText.split('•').map((s) => s.trim()).toList();
              if (parts.isNotEmpty) artist = parts.first;
              if (parts.isNotEmpty) durSec = _parseDurationStr(parts.last);
            }
          }
          if (title.isNotEmpty) {
            seen.add(vid);
            out.add(TrackItem(
              videoId: vid,
              title: title,
              artist: artist,
              durationSeconds: durSec,
              thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
              position: out.length,
            ));
          }
        }
      }
      for (final v in node.values) {
        _extractYtmSearchResults(v, out, seen);
      }
    } else if (node is List) {
      for (final v in node) {
        _extractYtmSearchResults(v, out, seen);
      }
    }
  }

  int _parseDurationStr(String raw) {
    final m = RegExp(r'^(\d+):(\d{1,2})(?::(\d{1,2}))?$').firstMatch(raw.trim());
    if (m == null) return 0;
    if (m.group(3) != null) {
      return int.parse(m.group(1)!) * 3600 + int.parse(m.group(2)!) * 60 + int.parse(m.group(3)!);
    }
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  /// Inserts a video into the user's YouTube Music playlist via YouTube Data API v3 (50 quota units).
  /// Throws [YoutubeApiUnauthorizedException] on 401 so caller refreshes/re-prompts auth cleanly.
  Future<void> addVideoToPlaylist({
    required String playlistId,
    required String videoId,
    required String accessToken,
  }) async {
    final safeId = _safeVideoId(videoId);
    final resp = await _http
        .post(
          Uri.parse('https://www.googleapis.com/youtube/v3/playlistItems?part=snippet'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'snippet': {
              'playlistId': _extractPlaylistId(playlistId),
              'resourceId': {
                'kind': 'youtube#video',
                'videoId': safeId,
              },
            },
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode == 401 ||
        (resp.statusCode == 403 && resp.body.contains('invalid_token'))) {
      throw const YoutubeApiUnauthorizedException();
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(_formatApiError('insert', resp.statusCode, resp.body));
    }
  }

  String _formatApiError(String op, int statusCode, String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) {
        final err = decoded['error'];
        final msg = (err is Map ? err['message'] : err)?.toString().trim() ?? '';
        if (msg.isNotEmpty) {
          final safeMsg = msg.length > 160 ? msg.substring(0, 160) : msg;
          return 'YouTube Data API $op ($statusCode): $safeMsg';
        }
      }
    } catch (_) {}
    return 'YouTube Data API $op (HTTP $statusCode)';
  }

  /// Removes a video from a YouTube playlist without paginating the full list:
  /// 1) GET /playlistItems?part=id&playlistId=...&videoId=... (1 quota unit)
  /// 2) DELETE /playlistItems?id={playlistItemId} (50 quota units)
  Future<void> removeVideoFromPlaylist({
    required String playlistId,
    required String videoId,
    required String accessToken,
  }) async {
    final cleanPlaylistId = _extractPlaylistId(playlistId);
    final safeId = _safeVideoId(videoId);
    final headers = {'Authorization': 'Bearer $accessToken'};

    final listUri = Uri.https(
      'www.googleapis.com',
      '/youtube/v3/playlistItems',
      {
        'part': 'id',
        'playlistId': cleanPlaylistId,
        'videoId': safeId,
        'maxResults': '5',
      },
    );
    final listResp = await _http
        .get(listUri, headers: headers)
        .timeout(const Duration(seconds: 12));

    if (listResp.statusCode == 401 ||
        (listResp.statusCode == 403 && listResp.body.contains('invalid_token'))) {
      throw const YoutubeApiUnauthorizedException();
    }
    if (listResp.statusCode < 200 || listResp.statusCode >= 300) {
      throw Exception(_formatApiError('list', listResp.statusCode, listResp.body));
    }

    final decoded = jsonDecode(listResp.body) as Map<String, dynamic>;
    final items = decoded['items'] as List<dynamic>? ?? const [];
    if (items.isEmpty) return;

    final playlistItemId = (items.first as Map<String, dynamic>)['id'] as String?;
    if (playlistItemId == null || playlistItemId.isEmpty) return;

    final delUri = Uri.https(
      'www.googleapis.com',
      '/youtube/v3/playlistItems',
      {'id': playlistItemId},
    );
    final delResp = await _http
        .delete(delUri, headers: headers)
        .timeout(const Duration(seconds: 12));

    if (delResp.statusCode == 401 ||
        (delResp.statusCode == 403 && delResp.body.contains('invalid_token'))) {
      throw const YoutubeApiUnauthorizedException();
    }
    if (delResp.statusCode < 200 || delResp.statusCode >= 300) {
      throw Exception(_formatApiError('delete', delResp.statusCode, delResp.body));
    }
  }

  /// Searches public playlists via InnerTube /youtubei/v1/search (0 Data API quota).
  /// Uses raw `EgIQAw==` (non-URL-encoded) in the JSON body to filter playlists.
  Future<List<PlaylistSearchItem>> searchPlaylists(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return const [];

    final resp = await _http
        .post(
          Uri.parse('https://www.youtube.com/youtubei/v1/search?prettyPrint=false'),
          headers: const {
            'Content-Type': 'application/json',
            'User-Agent': 'Mozilla/5.0',
          },
          body: jsonEncode({
            'context': {
              'client': {
                'clientName': 'WEB',
                'clientVersion': '2.20250101.00.00',
                'hl': 'es',
                'gl': 'PE',
              },
            },
            'query': query,
            'params': 'EgIQAw==',
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode != 200) {
      throw Exception('Error buscando playlists (HTTP ${resp.statusCode})');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final out = <PlaylistSearchItem>[];
    final seen = <String>{};
    _extractPlaylistSearchNodes(data, out, seen);
    return out;
  }

  void _extractPlaylistSearchNodes(
    dynamic node,
    List<PlaylistSearchItem> out,
    Set<String> seen,
  ) {
    if (out.length >= 20) return;
    if (node is Map) {
      if (node.containsKey('playlistRenderer')) {
        final r = node['playlistRenderer'] as Map?;
        final pid = r?['playlistId'] as String?;
        if (pid != null && pid.isNotEmpty && seen.add(pid)) {
          final title = _extractTextField(r?['title']).trim();
          final author = _extractTextField(r?['shortBylineText']).trim();
          final count = '${r?['videoCount'] ?? ''}';
          final thumbs =
              ((r?['thumbnails'] as List?)?.firstOrNull as Map?)?['thumbnails'] as List?;
          final thumbUrl = (thumbs != null && thumbs.isNotEmpty)
              ? ((thumbs.last as Map)['url'] as String? ?? '')
              : '';
          if (title.isNotEmpty) {
            out.add(PlaylistSearchItem(
              playlistId: pid,
              title: title,
              author: author.isNotEmpty ? author : 'YouTube',
              trackCountText: count.isNotEmpty ? '$count canciones' : 'Playlist',
              thumbnailUrl: thumbUrl,
            ));
          }
        }
      } else if (node.containsKey('lockupViewModel')) {
        final vm = node['lockupViewModel'] as Map?;
        final contentType = vm?['contentType'] as String? ?? '';
        final pid = vm?['contentId'] as String?;
        if (pid != null &&
            pid.isNotEmpty &&
            (contentType.contains('PLAYLIST') ||
                pid.startsWith('PL') ||
                pid.startsWith('OLAK')) &&
            seen.add(pid)) {
          final meta = (vm?['metadata'] as Map?)?['lockupMetadataViewModel'] as Map?;
          final title = _extractTextField(meta?['title']).trim();
          var author = '';
          final rows = ((meta?['metadata'] as Map?)?['contentMetadataViewModel']
              as Map?)?['metadataRows'] as List?;
          if (rows != null && rows.isNotEmpty) {
            final parts = (rows.first as Map?)?['metadataParts'] as List?;
            if (parts != null && parts.isNotEmpty) {
              author = _extractTextField((parts.first as Map?)?['text']).trim();
            }
          }
          final thumbUrl = _extractFirstThumbUrl(vm?['contentImage']);
          final badge = _extractBadgeText(vm?['contentImage']);
          if (title.isNotEmpty) {
            out.add(PlaylistSearchItem(
              playlistId: pid,
              title: title,
              author: author.isNotEmpty ? author : 'YouTube',
              trackCountText: badge.isNotEmpty ? badge : 'Playlist',
              thumbnailUrl: thumbUrl,
            ));
          }
        }
      }
      for (final v in node.values) {
        _extractPlaylistSearchNodes(v, out, seen);
      }
    } else if (node is List) {
      for (final v in node) {
        _extractPlaylistSearchNodes(v, out, seen);
      }
    }
  }

  String _extractFirstThumbUrl(dynamic node) {
    if (node is Map) {
      final url = node['url'];
      if (url is String && url.startsWith('http')) return url;
      for (final v in node.values) {
        final found = _extractFirstThumbUrl(v);
        if (found.isNotEmpty) return found;
      }
    } else if (node is List) {
      for (final v in node.reversed) {
        final found = _extractFirstThumbUrl(v);
        if (found.isNotEmpty) return found;
      }
    }
    return '';
  }

  String _extractBadgeText(dynamic node) {
    if (node is Map) {
      if (node.containsKey('thumbnailBadgeViewModel')) {
        final txt = (node['thumbnailBadgeViewModel'] as Map?)?['text'] as String?;
        if (txt != null && txt.trim().isNotEmpty) return txt.trim();
      }
      for (final v in node.values) {
        final found = _extractBadgeText(v);
        if (found.isNotEmpty) return found;
      }
    } else if (node is List) {
      for (final v in node) {
        final found = _extractBadgeText(v);
        if (found.isNotEmpty) return found;
      }
    }
    return '';
  }

  /// Fetches recommended tracks via InnerTube `/youtubei/v1/next` (0 Data API quota).
  /// Strict 4s timeout per request and falls back from `RDAMVM<id>` to `RD<id>`
  /// and then to the next seed if empty.
  Future<List<TrackItem>> fetchRecommendedTracks(
    List<String> seedVideoIds, {
    Set<String> excludeIds = const {},
    int limit = 16,
  }) async {
    final out = <TrackItem>[];
    final seen = <String>{...excludeIds};

    for (final rawSeed in seedVideoIds.take(4)) {
      if (out.length >= limit) break;
      if (!_validIdRegex.hasMatch(rawSeed)) continue;

      final candidates = ['RDAMVM$rawSeed', 'RD$rawSeed'];
      for (final mixPlaylistId in candidates) {
        if (out.length >= limit) break;
        try {
          final isYtm = mixPlaylistId.startsWith('RDAMVM');
          final uri = Uri.parse(
            isYtm
                ? 'https://music.youtube.com/youtubei/v1/next?prettyPrint=false'
                : 'https://www.youtube.com/youtubei/v1/next?prettyPrint=false',
          );
          final resp = await _http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'User-Agent': 'Mozilla/5.0',
                  if (isYtm) 'Origin': 'https://music.youtube.com',
                  if (isYtm) 'Referer': 'https://music.youtube.com/',
                },
                body: jsonEncode({
                  'context': {
                    'client': isYtm
                        ? {
                            'clientName': 'WEB_REMIX',
                            'clientVersion': '1.20250101.01.00',
                            'hl': 'es',
                            'gl': 'PE',
                          }
                        : {
                            'clientName': 'WEB',
                            'clientVersion': '2.20250101.00.00',
                            'hl': 'es',
                            'gl': 'PE',
                          },
                  },
                  'videoId': rawSeed,
                  'playlistId': mixPlaylistId,
                  'isAudioOnly': true,
                }),
              )
              .timeout(const Duration(seconds: 4));

          if (resp.statusCode != 200) continue;
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final before = out.length;
          _extractNextRecommendations(data, out, seen, limit);
          if (out.length > before) break;
        } catch (e) {
          debugPrint('[CARLITOS_REC] $mixPlaylistId timeout/err: $e');
        }
      }
    }

    return out;
  }

  void _extractNextRecommendations(
    dynamic node,
    List<TrackItem> out,
    Set<String> seen,
    int limit,
  ) {
    if (out.length >= limit) return;
    if (node is Map) {
      if (node.containsKey('playlistPanelVideoRenderer')) {
        final r = node['playlistPanelVideoRenderer'] as Map?;
        final vid = r?['videoId'] as String?;
        if (vid != null && _validIdRegex.hasMatch(vid) && seen.add(vid)) {
          final title = _extractTextField(r?['title']).trim();
          final artist = _extractTextField(r?['shortBylineText']).trim();
          final dur = _parseDurationStr(_extractTextField(r?['lengthText']));
          if (title.isNotEmpty && !_isUnavailableTitle(title)) {
            out.add(TrackItem(
              videoId: vid,
              title: title,
              artist: artist,
              durationSeconds: dur,
              thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
              position: out.length,
            ));
          }
        }
      }
      for (final v in node.values) {
        _extractNextRecommendations(v, out, seen, limit);
      }
    } else if (node is List) {
      for (final v in node) {
        _extractNextRecommendations(v, out, seen, limit);
      }
    }
  }

  void dispose() {
    _http.close();
    _yt.close();
  }
}

class YoutubeApiUnauthorizedException implements Exception {
  const YoutubeApiUnauthorizedException();
  @override
  String toString() => 'Token de YouTube expirado o no autorizado (401)';
}
