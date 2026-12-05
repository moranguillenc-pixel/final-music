import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models/track_item.dart';

class _CachedStream {
  final String url;
  final String codecLabel;
  final String mimeType;
  final String author;
  final double loudnessDb;
  final DateTime fetchedAt;

  _CachedStream(
    this.url,
    this.codecLabel,
    this.mimeType,
    this.author, {
    this.loudnessDb = 0.0,
  }) : fetchedAt = DateTime.now();

  bool get isFresh => DateTime.now().difference(fetchedAt).inHours < 4;
}

class YoutubeService {
  static const String visionOsUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/26.0 Safari/605.1.15';

  final YoutubeExplode _yt = YoutubeExplode();
  final http.Client _http = http.Client();
  final Map<String, _CachedStream> _streamCache = {};
  final Map<String, String> _preloadedFiles = {};
  final Set<String> _preloading = {};
  String? _visitorData;

  String? getPreloadedPath(String videoId) {
    final path = _preloadedFiles[videoId];
    if (path != null && File(path).existsSync()) return path;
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
        final req = http.Request('GET', uri)
          ..headers['User-Agent'] = visionOsUa;
        final resp = await _http.send(req);
        if (resp.statusCode >= 400) return;
        final sink = outFile.openWrite();
        await resp.stream.pipe(sink);
        await sink.flush();
        await sink.close();
      }
      _preloadedFiles[videoId] = outFile.path;

      // Keep at most 6 preloaded files (LRU eviction)
      while (_preloadedFiles.length > 6) {
        final oldestKey = _preloadedFiles.keys.first;
        final oldestPath = _preloadedFiles.remove(oldestKey);
        if (oldestPath != null) {
          try {
            await File(oldestPath).delete();
          } catch (_) {}
        }
      }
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
  }) async {
    if (forceRefresh) {
      _streamCache.remove(videoId);
      _visitorData = null;
    }
    final cached = _streamCache[videoId];
    if (cached != null && cached.isFresh && !preferAacOrHls) return cached;

    Object? lastErr;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await _resolveOnce(videoId, preferAacOrHls: preferAacOrHls);
      } catch (e) {
        lastErr = e;
        _visitorData = null;
        if (attempt < 2) {
          await Future.delayed(Duration(milliseconds: 700 * (attempt + 1)));
        }
      }
    }
    throw Exception('Red inestable: $lastErr');
  }

  Future<_CachedStream> _resolveOnce(
    String videoId, {
    bool preferAacOrHls = false,
  }) async {
    final vdata = await _getVisitorData();
    final body = jsonEncode({
      'videoId': videoId,
      'context': {
        'client': {
          'clientName': 'VISIONOS',
          'clientVersion': '1.02',
          'deviceMake': 'Apple',
          'deviceModel': 'RealityDevice17,1',
          'userAgent': visionOsUa,
          'osName': 'visionOS',
          'osVersion': '26.5.23O471',
          'hl': 'en',
          'visitorData': vdata,
        },
      },
      'contentCheckOk': true,
      'racyCheckOk': true,
    });

    final resp = await _http
        .post(
          Uri.parse('https://www.youtube.com/youtubei/v1/player?prettyPrint=false'),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': visionOsUa,
            'X-YouTube-Client-Name': '101',
            'X-YouTube-Client-Version': '1.02',
            'X-Goog-Visitor-Id': vdata,
            'Origin': 'https://www.youtube.com',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) {
      throw Exception('InnerTube HTTP ${resp.statusCode}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final status = (data['playabilityStatus'] as Map<String, dynamic>?)?['status'];
    final author = ((data['videoDetails'] as Map<String, dynamic>?)?['author'] as String? ?? '')
        .replaceAll(' - Topic', '')
        .trim();
    final streaming = data['streamingData'] as Map<String, dynamic>?;
    if (streaming == null) {
      throw Exception('Stream no disponible ($status)');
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

    Map<String, dynamic>? chosen;
    if (audioFormats.isNotEmpty) {
      if (preferAacOrHls) {
        final aac = audioFormats
            .where((f) => (f['mimeType'] as String).contains('mp4'))
            .toList();
        final pool = aac.isNotEmpty ? aac : audioFormats;
        pool.sort((a, b) => ((b['bitrate'] as num?) ?? 0)
            .compareTo((a['bitrate'] as num?) ?? 0));
        chosen = pool.first;
      } else {
        // Prefer Opus (webm) or highest bitrate AAC (m4a)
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
        final entry = _CachedStream(hls, 'HLS AUDIO', 'application/x-mpegURL', author);
        _streamCache[videoId] = entry;
        return entry;
      }
    }

    if (chosen != null) {
      final mime = chosen['mimeType'] as String? ?? 'audio/mp4';
      final kbps = (((chosen['bitrate'] as num?) ?? 128000) / 1000).round();
      final isOpus = mime.contains('opus') || mime.contains('webm');
      final label = '${isOpus ? "OPUS" : "AAC"} $kbps';
      final audioCfg =
          (data['playerConfig'] as Map<String, dynamic>?)?['audioConfig']
              as Map<String, dynamic>?;
      final perceptual = (audioCfg?['perceptualLoudnessDb'] as num?)?.toDouble();
      final targetLkfs = (audioCfg?['loudnessTargetLkfs'] as num?)?.toDouble() ?? -14.0;
      final loudnessDb = (chosen['loudnessDb'] as num?)?.toDouble() ??
          (perceptual != null ? perceptual - targetLkfs : 0.0);
      final entry = _CachedStream(
        chosen['url'] as String,
        label,
        mime,
        author,
        loudnessDb: loudnessDb,
      );
      _streamCache[videoId] = entry;
      return entry;
    }

    final hls = streaming['hlsManifestUrl'] as String?;
    if (hls != null && hls.isNotEmpty) {
      final entry = _CachedStream(hls, 'HLS AUDIO', 'application/x-mpegURL', author);
      _streamCache[videoId] = entry;
      return entry;
    }

    throw Exception('Sin formato de audio para $videoId');
  }

  Future<({String url, String codec, String author, double loudnessDb, Map<String, String> headers})>
      getAudioStream(
    String videoId, {
    bool forceRefresh = false,
    bool preferAacOrHls = false,
  }) async {
    final entry = await _resolveViaVisionOs(
      videoId,
      forceRefresh: forceRefresh,
      preferAacOrHls: preferAacOrHls,
    );
    return (
      url: entry.url,
      codec: entry.codecLabel,
      author: entry.author,
      loudnessDb: entry.loudnessDb,
      headers: {'User-Agent': visionOsUa},
    );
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

  Future<List<TrackItem>> fetchPlaylistTracks(String playlistIdOrUrl) async {
    final id = _extractPlaylistId(playlistIdOrUrl);
    final innerTubeTracks = await _fetchPlaylistViaInnerTube(id);
    if (innerTubeTracks.isNotEmpty) {
      return innerTubeTracks;
    }

    // Fallback to youtube_explode_dart for legacy playlist formats
    final videos = await _yt.playlists.getVideos(id).toList();
    final list = <TrackItem>[];
    for (var i = 0; i < videos.length; i++) {
      final v = videos[i];
      final normalized = _normalizeFetchedTrack(
        videoId: v.id.value,
        title: v.title,
        artist: v.author,
        durationSeconds: v.duration?.inSeconds ?? 0,
        thumbnailUrl: v.thumbnails.mediumResUrl,
        position: list.length,
      );
      if (normalized != null) list.add(normalized);
    }
    return list;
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

  Future<List<TrackItem>> _fetchPlaylistViaInnerTube(String playlistId) async {
    final browseId = playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
    const ctx = {
      'client': {'clientName': 'WEB', 'clientVersion': '2.20250101.00.00'},
    };
    final list = <TrackItem>[];
    final seenTokens = <String>{};

    Map<String, dynamic> data = await _postBrowse({
      'context': ctx,
      'browseId': browseId,
    });

    for (var page = 0; page < 40; page++) {
      final tokens = <String>[];
      _extractBrowseNodes(data, list, tokens);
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
    return list;
  }

  Future<Map<String, dynamic>> _postBrowse(Map<String, dynamic> body) async {
    final resp = await _http
        .post(
          Uri.parse('https://www.youtube.com/youtubei/v1/browse?prettyPrint=false'),
          headers: const {
            'Content-Type': 'application/json',
            'User-Agent': 'Mozilla/5.0',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('YouTube devolvió HTTP ${resp.statusCode}');
    }
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  void _extractBrowseNodes(
    dynamic node,
    List<TrackItem> out,
    List<String> tokens,
  ) {
    if (node is Map) {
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
        if (vid != null && _validIdRegex.hasMatch(vid) && title.isNotEmpty) {
          final item = _normalizeFetchedTrack(
            videoId: vid,
            title: title,
            artist: artist,
            durationSeconds: 0,
            thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            position: out.length,
          );
          if (item != null) out.add(item);
        }
      } else if (node.containsKey('playlistVideoRenderer')) {
        final r = node['playlistVideoRenderer'] as Map?;
        final vid = r?['videoId'] as String?;
        final titleRuns = (r?['title'] as Map?)?['runs'] as List?;
        final title = titleRuns?.map((e) => (e as Map)['text'] ?? '').join() ?? '';
        final artistRuns = (r?['shortBylineText'] as Map?)?['runs'] as List?;
        final artist = artistRuns?.map((e) => (e as Map)['text'] ?? '').join() ?? '';
        final dur = int.tryParse('${r?['lengthSeconds'] ?? 0}') ?? 0;
        if (vid != null && _validIdRegex.hasMatch(vid) && title.isNotEmpty) {
          final item = _normalizeFetchedTrack(
            videoId: vid,
            title: title,
            artist: artist,
            durationSeconds: dur,
            thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            position: out.length,
          );
          if (item != null) out.add(item);
        }
      }
      if (node.containsKey('continuationCommand')) {
        final tok = (node['continuationCommand'] as Map?)?['token'] as String?;
        if (tok != null && tok.isNotEmpty && !tokens.contains(tok)) {
          tokens.add(tok);
        }
      }
      for (final v in node.values) {
        _extractBrowseNodes(v, out, tokens);
      }
    } else if (node is List) {
      for (final v in node) {
        _extractBrowseNodes(v, out, tokens);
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
    if (await outFile.exists() && await outFile.length() > 1024) {
      return outFile.path;
    }

    final req = http.Request('GET', uri)
      ..headers['User-Agent'] = visionOsUa;
    final resp = await _http.send(req);
    if (resp.statusCode >= 400) {
      throw Exception('Descarga falló (HTTP ${resp.statusCode})');
    }
    final sink = outFile.openWrite();
    await resp.stream.pipe(sink);
    await sink.flush();
    await sink.close();
    return outFile.path;
  }

  String _extractPlaylistId(String input) {
    final match = RegExp(r'[?&]list=([a-zA-Z0-9_-]+)').firstMatch(input);
    if (match != null) return match.group(1)!;
    return input.trim();
  }

  void dispose() {
    _http.close();
    _yt.close();
  }
}
