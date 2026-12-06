import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/track_item.dart';
import 'database_service.dart';

class SanitizedMeta {
  final String title;
  final String artist;
  final String? splitArtist;
  final String? splitTitle;

  const SanitizedMeta({
    required this.title,
    required this.artist,
    this.splitArtist,
    this.splitTitle,
  });
}

class LyricsService {
  static const _userAgent =
      'TheFinalMusic/2.0 (https://github.com/moranguillenc-pixel/final-music)';
  static const _httpTimeout = Duration(seconds: 4);
  static final _lrcRegex = RegExp(r'^\[(\d{2}):(\d{2})\.(\d{2,3})\]\s*(.*)$');

  final DatabaseService _db;
  final Set<String> _notFoundCache = {};

  LyricsService(this._db);

  static SanitizedMeta sanitizeMetadata(String rawTitle, String rawArtist) {
    String? splitArtist;
    String? splitTitle;

    // Extract "Artist - Song" from compound YouTube titles before stripping
    final dashParts = rawTitle.split(' - ');
    if (dashParts.length >= 2) {
      final left = _cleanArtist(dashParts.first);
      final right = _cleanTitle(dashParts.sublist(1).join(' - '));
      if (left.isNotEmpty && right.isNotEmpty) {
        splitArtist = left;
        splitTitle = right;
      }
    }

    final artist = _cleanArtist(rawArtist);
    final title = _cleanTitle(rawTitle);

    return SanitizedMeta(
      title: title,
      artist: artist == 'YouTube Music' ? '' : artist,
      splitArtist: splitArtist,
      splitTitle: splitTitle,
    );
  }

  static String _cleanArtist(String input) {
    return input
        .replaceAll(RegExp(r'\s*-\s*Topic\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'VEVO\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(Oficial|Official)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\(.*?\)|\s*\[.*?\]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _cleanTitle(String input) {
    return input
        .replaceAll(
          RegExp(
            r'\((?:[^)]*(?:official|video|audio|lyrics?|letra|hd|4k|hq|visualizer|mv|m/v|remaster|live|version|spanish|español|cover|feat\.?|ft\.?)[^)]*)\)',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'\[(?:[^\]]*(?:official|video|audio|lyrics?|letra|hd|4k|hq|mv|m/v|español|spanish|latino|full|cover)[^\]]*)\]',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'【.*?】'), ' ')
        .replaceAll(RegExp(r'\b(ft\.?|feat\.?)\s+[^(\[•|]+', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'•.*$|\|.*$|@\S+'), ' ')
        .replaceAll(
          RegExp(
            r'\b(full size|official video|official music video|music video|m/v|lyric video|audio|hd|4k)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[^\w\s\u00C0-\u024F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\x27-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<List<LyricLine>> fetchLyrics(
    TrackItem track, {
    int? actualDurationSec,
  }) async {
    // Step 1: SQLite local cache (instant + offline)
    final (cachedRaw, cachedTrans) = await _db.getCachedLyrics(track.videoId);
    if (cachedRaw != null) {
      final parsed = _parseLrc(cachedRaw);
      if (cachedTrans != null && cachedTrans.length == parsed.length) {
        return [
          for (var i = 0; i < parsed.length; i++)
            parsed[i].copyWith(translation: cachedTrans[i]),
        ];
      }
      return parsed;
    }

    // RAM-only miss cache for the current session
    if (_notFoundCache.contains(track.videoId)) return [];

    final meta = sanitizeMetadata(track.title, track.artist);
    final targetDur = (actualDurationSec != null && actualDurationSec > 0)
        ? actualDurationSec
        : track.durationSeconds;
    final wantSpanish = RegExp(
      r'(español|spanish|latino|fandub)',
      caseSensitive: false,
    ).hasMatch('${track.title} ${track.artist}');

    // Step 2: LRCLIB (/api/get then /api/search with duration prioritization)
    String? raw = await _fetchFromLrclib(
      meta: meta,
      durationSec: targetDur,
      wantSpanish: wantSpanish,
    );

    // Step 3: YouTube Music native lyrics (InnerTube WEB_REMIX)
    raw ??= await _fetchFromYouTubeMusic(track.videoId);

    // Step 4: Lyrics.ovh plain lyrics fallback
    raw ??= await _fetchFromLyricsOvh(meta);

    if (raw == null || raw.trim().isEmpty) {
      _notFoundCache.add(track.videoId);
      return [];
    }

    await _db.saveLyricsCache(track.videoId, raw);
    return _parseLrc(raw);
  }

  Future<String?> _fetchFromLrclib({
    required SanitizedMeta meta,
    required int durationSec,
    required bool wantSpanish,
  }) async {
    final pairs = <(String artist, String title)>[
      if (meta.artist.isNotEmpty && meta.title.isNotEmpty) (meta.artist, meta.title),
      if (meta.splitArtist != null && meta.splitTitle != null)
        (meta.splitArtist!, meta.splitTitle!),
    ];

    // 2a. Exact /api/get when artist, title, and duration are available
    if (durationSec > 0) {
      for (final (artist, title) in pairs) {
        try {
          final uri = Uri.https('lrclib.net', '/api/get', {
            'artist_name': artist,
            'track_name': title,
            'duration': '$durationSec',
          });
          final resp = await http
              .get(uri, headers: const {'User-Agent': _userAgent})
              .timeout(_httpTimeout);
          if (resp.statusCode == 200) {
            final m = jsonDecode(resp.body) as Map<String, dynamic>;
            final synced = (m['syncedLyrics'] as String?)?.trim() ?? '';
            final plain = (m['plainLyrics'] as String?)?.trim() ?? '';
            if (synced.isNotEmpty) return synced;
            if (plain.isNotEmpty) return plain;
          }
        } catch (e) {
          debugPrint('[CARLITOS_LYRICS] lrclib /get error: $e');
        }
      }
    }

    // 2b. Fallback to /api/search and rank by duration tolerance & synced preference
    final queries = <String>[
      if (meta.artist.isNotEmpty && meta.title.isNotEmpty) '${meta.artist} ${meta.title}',
      if (meta.splitArtist != null && meta.splitTitle != null)
        '${meta.splitArtist} ${meta.splitTitle}',
      if (meta.title.isNotEmpty) meta.title,
    ].toSet();

    for (final q in queries) {
      try {
        final uri = Uri.https('lrclib.net', '/api/search', {'q': q});
        final resp = await http
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(_httpTimeout);
        if (resp.statusCode != 200) continue;
        final results = jsonDecode(resp.body) as List<dynamic>;
        if (results.isEmpty) continue;

        final picked = _pickBestLrclibMatch(
          results: results,
          meta: meta,
          durationSec: durationSec,
          wantSpanish: wantSpanish,
        );
        if (picked != null) return picked;
      } catch (e) {
        debugPrint('[CARLITOS_LYRICS] lrclib /search error: $e');
      }
    }
    return null;
  }

  String? _pickBestLrclibMatch({
    required List<dynamic> results,
    required SanitizedMeta meta,
    required int durationSec,
    required bool wantSpanish,
  }) {
    Map<String, dynamic>? best;
    var bestScore = -999;

    final targetTitle = (meta.splitTitle ?? meta.title).toLowerCase();
    final targetArtist = (meta.splitArtist ?? meta.artist).toLowerCase();

    for (final r in results) {
      final m = r as Map<String, dynamic>;
      final synced = (m['syncedLyrics'] as String?)?.trim() ?? '';
      final plain = (m['plainLyrics'] as String?)?.trim() ?? '';
      if (synced.isEmpty && plain.isEmpty) continue;

      final candDur = (m['duration'] as num?)?.round() ?? 0;
      final candTitle = (m['trackName'] as String? ?? '').toLowerCase();
      final candArtist = (m['artistName'] as String? ?? '').toLowerCase();

      var score = synced.isNotEmpty ? 50 : 20;

      if (durationSec > 0 && candDur > 0) {
        final diff = (candDur - durationSec).abs();
        if (diff <= 5) {
          score += 100;
        } else if (diff <= 20) {
          final titleMatch = targetTitle.isNotEmpty &&
              (candTitle.contains(targetTitle) || targetTitle.contains(candTitle));
          final artistMatch = targetArtist.isEmpty ||
              candArtist.contains(targetArtist) ||
              targetArtist.contains(candArtist);
          if (titleMatch && artistMatch) {
            score += 65 - diff;
          } else {
            score += 10;
          }
        } else {
          // Far duration mismatch: penalize heavily rather than hard-fail if nothing else exists
          score -= 40;
        }
      }

      if (wantSpanish) {
        final txt = '$synced $plain'.toLowerCase();
        if (RegExp(r'[áéíóúñ¿¡]|\b(que|como|para|por|con|una|todo|pero|amor)\b')
            .hasMatch(txt)) {
          score += 35;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        best = m;
      }
    }

    if (best == null || bestScore < 0) return null;
    final synced = (best['syncedLyrics'] as String?)?.trim() ?? '';
    final plain = (best['plainLyrics'] as String?)?.trim() ?? '';
    return synced.isNotEmpty ? synced : plain;
  }

  Future<String?> _fetchFromYouTubeMusic(String videoId) async {
    const ctx = {
      'client': {
        'clientName': 'WEB_REMIX',
        'clientVersion': '1.20250101.01.00',
        'hl': 'es',
      },
    };
    try {
      final nextResp = await http
          .post(
            Uri.parse('https://music.youtube.com/youtubei/v1/next?prettyPrint=false'),
            headers: const {
              'Content-Type': 'application/json',
              'User-Agent': _userAgent,
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode({'context': ctx, 'videoId': videoId}),
          )
          .timeout(_httpTimeout);
      if (nextResp.statusCode != 200) return null;

      final match = RegExp(r'"browseId":"(MPLYt[^"]+)"').firstMatch(nextResp.body);
      if (match == null) return null;
      final lyricsBrowseId = match.group(1)!;

      final browseResp = await http
          .post(
            Uri.parse('https://music.youtube.com/youtubei/v1/browse?prettyPrint=false'),
            headers: const {
              'Content-Type': 'application/json',
              'User-Agent': _userAgent,
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode({'context': ctx, 'browseId': lyricsBrowseId}),
          )
          .timeout(_httpTimeout);
      if (browseResp.statusCode != 200) return null;

      final data = jsonDecode(browseResp.body);
      final text = _extractYtmLyrics(data);
      return (text != null && text.trim().isNotEmpty) ? text.trim() : null;
    } catch (e) {
      debugPrint('[CARLITOS_LYRICS] YTM native error: $e');
      return null;
    }
  }

  String? _extractYtmLyrics(dynamic node) {
    if (node is Map) {
      if (node.containsKey('musicDescriptionShelfRenderer')) {
        final shelf = node['musicDescriptionShelfRenderer'] as Map?;
        final runs = (shelf?['description'] as Map?)?['runs'] as List?;
        if (runs != null && runs.isNotEmpty) {
          return runs.map((r) => (r as Map)['text'] ?? '').join();
        }
      }
      for (final v in node.values) {
        final found = _extractYtmLyrics(v);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final v in node) {
        final found = _extractYtmLyrics(v);
        if (found != null) return found;
      }
    }
    return null;
  }

  Future<String?> _fetchFromLyricsOvh(SanitizedMeta meta) async {
    final pairs = <(String artist, String title)>[
      if (meta.artist.isNotEmpty && meta.title.isNotEmpty) (meta.artist, meta.title),
      if (meta.splitArtist != null && meta.splitTitle != null)
        (meta.splitArtist!, meta.splitTitle!),
    ];
    for (final (artist, title) in pairs) {
      try {
        final uri = Uri.https(
          'api.lyrics.ovh',
          '/v1/${Uri.encodeComponent(artist)}/${Uri.encodeComponent(title)}',
        );
        final resp = await http
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(_httpTimeout);
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final text = (data['lyrics'] as String?)?.trim();
          if (text != null && text.isNotEmpty) return text;
        }
      } catch (e) {
        debugPrint('[CARLITOS_LYRICS] lyrics.ovh error: $e');
      }
    }
    return null;
  }

  Future<List<LyricLine>> translateToSpanish(
    TrackItem track,
    List<LyricLine> lines,
  ) async {
    if (lines.isEmpty) return lines;
    final (cachedRaw, cachedTrans) = await _db.getCachedLyrics(track.videoId);
    if (cachedTrans != null && cachedTrans.length == lines.length) {
      return [
        for (var i = 0; i < lines.length; i++)
          lines[i].copyWith(translation: cachedTrans[i]),
      ];
    }

    final translations = List<String>.filled(lines.length, '');
    const batchSize = 18;
    final tasks = <Future<void>>[];

    for (var start = 0; start < lines.length; start += batchSize) {
      final batchStart = start;
      final end = (start + batchSize > lines.length) ? lines.length : start + batchSize;
      final chunkLines = lines.sublist(start, end);
      final joined = chunkLines.map((l) => l.text.isEmpty ? ' ' : l.text).join('\n');

      tasks.add(() async {
        try {
          final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
            'client': 'gtx',
            'sl': 'auto',
            'tl': 'es',
            'dt': 't',
          });
          final resp = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8'},
                body: {'q': joined},
              )
              .timeout(_httpTimeout);
          if (resp.statusCode == 200) {
            final data = jsonDecode(resp.body) as List<dynamic>;
            final segments = data[0] as List<dynamic>;
            final full = segments.map((c) => (c as List<dynamic>)[0] as String).join();
            final split = full.split('\n');
            for (var i = 0; i < chunkLines.length; i++) {
              final t = i < split.length ? split[i].trim() : '';
              translations[batchStart + i] =
                  t.toLowerCase() == chunkLines[i].text.toLowerCase() ? '' : t;
            }
          }
        } catch (e) {
          debugPrint('[CARLITOS_LYRICS] translate error: $e');
        }
      }());
    }

    await Future.wait(tasks);

    if (cachedRaw != null) {
      await _db.saveLyricsCache(track.videoId, cachedRaw, translations: translations);
    }

    return [
      for (var i = 0; i < lines.length; i++)
        lines[i].copyWith(translation: translations[i]),
    ];
  }

  List<LyricLine> _parseLrc(String raw) {
    final lines = <LyricLine>[];
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final match = _lrcRegex.firstMatch(trimmed);
      if (match != null) {
        final min = int.parse(match.group(1)!);
        final sec = int.parse(match.group(2)!);
        final msStr = match.group(3)!;
        final ms = msStr.length == 2 ? int.parse(msStr) * 10 : int.parse(msStr);
        final text = match.group(4)!.trim();
        if (text.isNotEmpty) {
          lines.add(LyricLine(
            timestamp: Duration(minutes: min, seconds: sec, milliseconds: ms),
            text: text,
          ));
        }
      } else if (!trimmed.startsWith('[')) {
        lines.add(LyricLine(timestamp: Duration.zero, text: trimmed));
      }
    }
    return lines;
  }
}
