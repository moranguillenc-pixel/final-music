import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/track_item.dart';
import 'database_service.dart';

class SanitizedMeta {
  final String title;
  final String artist;
  final String? splitArtist;
  final String? splitTitle;
  final List<String> artistHints;

  const SanitizedMeta({
    required this.title,
    required this.artist,
    this.splitArtist,
    this.splitTitle,
    this.artistHints = const [],
  });
}

class LyricsCandidate {
  final String trackName;
  final String artistName;
  final int durationSec;
  final String syncedLyrics;
  final String plainLyrics;

  const LyricsCandidate({
    required this.trackName,
    required this.artistName,
    required this.durationSec,
    required this.syncedLyrics,
    required this.plainLyrics,
  });

  bool get hasSynced => syncedLyrics.isNotEmpty;
  String get bestRaw => hasSynced ? syncedLyrics : plainLyrics;

  String get formattedDuration {
    if (durationSec <= 0) return '--:--';
    final m = durationSec ~/ 60;
    final s = durationSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class LyricsService {
  static const _userAgent =
      'TheFinalMusic/2.0 (https://github.com/moranguillenc-pixel/final-music)';
  static const _httpTimeout = Duration(seconds: 4);
  static final _lrcRegex = RegExp(r'^\[(\d{2}):(\d{2})\.(\d{2,3})\]\s*(.*)$');

  final DatabaseService _db;
  final Set<String> _notFoundCache = {};
  Map<String, String>? _seedLyrics;

  LyricsService(this._db);

  Future<Map<String, String>> _loadSeedLyrics() async {
    if (_seedLyrics != null) return _seedLyrics!;
    try {
      final rawJson = await rootBundle.loadString('assets/lyrics_seed.json');
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      _seedLyrics = decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      _seedLyrics = {};
    }
    return _seedLyrics!;
  }

  static bool _isGenericArtist(String raw) {
    final lower = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s\u00C0-\u024F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (lower.isEmpty) return true;
    return lower == 'youtube music' ||
        lower == 'various artists' ||
        lower == 'topic' ||
        lower == 'unknown' ||
        lower == 'desconocido' ||
        lower == 'autores varios' ||
        lower == 'varios artistas';
  }

  static List<String> _splitArtistHints(String raw) {
    final out = <String>[];
    final parts = raw.split(
      RegExp(r'\s*(?:,|&|\bft\.?|\bfeat\.?|\bfeaturing\b|\bx\b)\s*',
          caseSensitive: false),
    );
    for (final part in parts) {
      final cleaned = _cleanArtist(part);
      if (!_isGenericArtist(cleaned)) {
        out.add(cleaned);
      }
    }
    return out;
  }

  static List<String> _extractFeaturedFromTitle(String rawTitle) {
    final out = <String>[];
    final featRegex = RegExp(
      r'\b(?:ft\.?|feat\.?|featuring)\s+([^()\[\]•|]+)',
      caseSensitive: false,
    );
    for (final m in featRegex.allMatches(rawTitle)) {
      final chunk = m.group(1) ?? '';
      out.addAll(_splitArtistHints(chunk));
    }
    return out;
  }

  static SanitizedMeta sanitizeMetadata(String rawTitle, String rawArtist) {
    String? splitArtist;
    String? splitTitle;

    // Extract "Artist - Song" from compound YouTube titles before stripping
    final dashParts = rawTitle.split(' - ');
    if (dashParts.length >= 2) {
      final left = _cleanArtist(dashParts.first);
      final right = _cleanTitle(dashParts.sublist(1).join(' - '));
      if (!_isGenericArtist(left) && right.isNotEmpty) {
        splitArtist = left;
        splitTitle = right;
      }
    }

    final cleanedArtist = _cleanArtist(rawArtist);
    final safeArtist = _isGenericArtist(cleanedArtist) ? '' : cleanedArtist;
    final title = _cleanTitle(rawTitle);

    final hints = <String>[];
    final seenLower = <String>{};
    void addAllUnique(Iterable<String> candidates) {
      for (final c in candidates) {
        final key = c.toLowerCase();
        if (key.isNotEmpty && seenLower.add(key)) {
          hints.add(c);
        }
      }
    }

    if (safeArtist.isNotEmpty) {
      addAllUnique(_splitArtistHints(safeArtist));
    }
    if (splitArtist != null) {
      addAllUnique(_splitArtistHints(splitArtist));
    }
    addAllUnique(_extractFeaturedFromTitle(rawTitle));

    return SanitizedMeta(
      title: title,
      artist: safeArtist,
      splitArtist: splitArtist,
      splitTitle: splitTitle,
      artistHints: hints,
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
            r'\((?:[^)]*(?:official|video|videoclip|audio|lyrics?|letra|hd|4k|hq|visualizer|mv|m/v|remaster|live|en\s*vivo|en\s*directo|estudio|acoustic|ac[uú]stico|version|versi[oó]n|spanish|español|cover|feat\.?|ft\.?)[^)]*)\)',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'\[(?:[^\]]*(?:official|video|videoclip|audio|lyrics?|letra|hd|4k|hq|mv|m/v|live|en\s*vivo|español|spanish|latino|full|cover)[^\]]*)\]',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'【.*?】'), ' ')
        .replaceAll(RegExp(r'\b(ft\.?|feat\.?)\s+[^(\[•|]+', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'•.*$|\|.*$|@\S+'), ' ')
        .replaceAll(
          RegExp(
            r'\b(full size|official video|official music video|music video|m/v|lyric video|en vivo|en directo|videoclip|audio|hd|4k)\b',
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
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      _notFoundCache.remove(track.videoId);
      await _db.deleteLyricsCache(track.videoId);
    } else {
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

      // Step 1.5: Pre-generated offline seed (RTX 4050 / verified LRC)
      final seedMap = await _loadSeedLyrics();
      final seedRaw = seedMap[track.videoId];
      if (seedRaw != null && seedRaw.trim().isNotEmpty) {
        await _db.saveLyricsCache(track.videoId, seedRaw);
        return _parseLrc(seedRaw);
      }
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

    // Step 2: LRCLIB (/api/get then /api/search with smart ±25s duration scoring)
    String? raw = await _fetchFromLrclib(
      meta: meta,
      durationSec: targetDur,
      wantSpanish: wantSpanish,
    );

    // Step 2.5: YouTube native timedtext captions (real [mm:ss] sync for MV/anime/K-pop)
    raw ??= await _fetchFromYouTubeCaptions(
      track.videoId,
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
      if (meta.artist.isEmpty && meta.artistHints.isNotEmpty && meta.title.isNotEmpty)
        (meta.artistHints.first, meta.splitTitle ?? meta.title),
    ];

    // 2a. Exact /api/get when artist, title, and duration are available
    String? plainGetFallback;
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
            final candDur = (m['duration'] as num?)?.round() ?? 0;
            final durDiff = (candDur > 0 && durationSec > 0)
                ? (candDur - durationSec).abs()
                : 999;
            final synced = (m['syncedLyrics'] as String?)?.trim() ?? '';
            final plain = (m['plainLyrics'] as String?)?.trim() ?? '';
            // Accept syncedLyrics ONLY within <= 5s to prevent intro/outro drift.
            if (synced.isNotEmpty && durDiff <= 5) return synced;
            // Hold plainLyrics as fallback so /api/search still gets a chance to find syncedLyrics!
            if (plain.isNotEmpty && plainGetFallback == null) {
              plainGetFallback = plain;
            }
          }
        } catch (e) {
          debugPrint('[CARLITOS_LYRICS] lrclib /get error: $e');
        }
      }
    }

    // 2b. Fallback to /api/search with strict artist + <=8s duration verification
    final cleanTitle = meta.splitTitle ?? meta.title;
    final queries = <String>[
      if (meta.artist.isNotEmpty && meta.title.isNotEmpty) '${meta.artist} ${meta.title}',
      if (meta.splitArtist != null && meta.splitTitle != null)
        '${meta.splitArtist} ${meta.splitTitle}',
      if (meta.artistHints.isNotEmpty && cleanTitle.isNotEmpty)
        '${meta.artistHints.first} $cleanTitle',
      if (cleanTitle.isNotEmpty) cleanTitle,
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
    return plainGetFallback;
  }

  /// Searches LRCLIB candidates for manual selection ("Elegir letra"),
  /// prioritizing synced [mm:ss] results and closest duration.
  Future<List<LyricsCandidate>> searchCandidates(
    TrackItem track, {
    int? actualDurationSec,
    String? customQuery,
  }) async {
    final meta = sanitizeMetadata(track.title, track.artist);
    final targetDur = (actualDurationSec != null && actualDurationSec > 0)
        ? actualDurationSec
        : track.durationSeconds;
    final cleanTitle = meta.splitTitle ?? meta.title;

    final queries = <String>[
      if (customQuery != null && customQuery.trim().isNotEmpty) customQuery.trim(),
      if (meta.artist.isNotEmpty && cleanTitle.isNotEmpty) '${meta.artist} $cleanTitle',
      if (cleanTitle.isNotEmpty) cleanTitle,
    ].toSet();

    final seenKeys = <String>{};
    final out = <LyricsCandidate>[];

    for (final q in queries) {
      try {
        final uri = Uri.https('lrclib.net', '/api/search', {'q': q});
        final resp = await http
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(_httpTimeout);
        if (resp.statusCode != 200) continue;
        final results = jsonDecode(resp.body) as List<dynamic>;
        for (final r in results) {
          final m = r as Map<String, dynamic>;
          final synced = (m['syncedLyrics'] as String?)?.trim() ?? '';
          final plain = (m['plainLyrics'] as String?)?.trim() ?? '';
          if (synced.isEmpty && plain.isEmpty) continue;
          final tName = (m['trackName'] as String?)?.trim() ?? '';
          final aName = (m['artistName'] as String?)?.trim() ?? '';
          final dur = (m['duration'] as num?)?.round() ?? 0;
          final key = '${tName.toLowerCase()}|${aName.toLowerCase()}|$dur|${synced.isNotEmpty}';
          if (!seenKeys.add(key)) continue;
          out.add(LyricsCandidate(
            trackName: tName,
            artistName: aName,
            durationSec: dur,
            syncedLyrics: synced,
            plainLyrics: plain,
          ));
        }
        if (out.length >= 12) break;
      } catch (e) {
        debugPrint('[CARLITOS_LYRICS] searchCandidates error: $e');
      }
    }

    out.sort((a, b) {
      if (a.hasSynced != b.hasSynced) return a.hasSynced ? -1 : 1;
      if (targetDur > 0) {
        final da = a.durationSec > 0 ? (a.durationSec - targetDur).abs() : 9999;
        final db = b.durationSec > 0 ? (b.durationSec - targetDur).abs() : 9999;
        return da.compareTo(db);
      }
      return 0;
    });
    return out.take(15).toList();
  }

  /// Saves a manually selected candidate into SQLite cache and parses it.
  Future<List<LyricLine>> applyManualCandidate(
    TrackItem track,
    LyricsCandidate candidate,
  ) async {
    final raw = candidate.bestRaw;
    _notFoundCache.remove(track.videoId);
    await _db.saveLyricsCache(track.videoId, raw);
    return _parseLrc(raw);
  }

  @visibleForTesting
  static String? pickBestLrclibMatchForTest({
    required List<dynamic> results,
    required SanitizedMeta meta,
    required int durationSec,
    bool wantSpanish = false,
  }) =>
      _pickBestLrclibMatch(
        results: results,
        meta: meta,
        durationSec: durationSec,
        wantSpanish: wantSpanish,
      );

  static String _normCompare(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^\w\s\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _artistMatchesCandidate(String candArtistRaw, List<String> hints) {
    if (hints.isEmpty) return false;
    final normCand = _normCompare(candArtistRaw);
    if (normCand.isEmpty) return false;
    final candParts = _splitArtistHints(candArtistRaw).map(_normCompare).toList();

    for (final hint in hints) {
      final normHint = _normCompare(hint);
      if (normHint.length < 2) continue;
      if (normCand.contains(normHint) || normHint.contains(normCand)) {
        return true;
      }
      for (final cp in candParts) {
        if (cp.length >= 2 && (cp == normHint || cp.contains(normHint) || normHint.contains(cp))) {
          return true;
        }
      }
    }
    return false;
  }

  static String? _pickBestLrclibMatch({
    required List<dynamic> results,
    required SanitizedMeta meta,
    required int durationSec,
    required bool wantSpanish,
  }) {
    // Hard gate: never blindly pick an LRCLIB search result without artist hints.
    if (meta.artistHints.isEmpty) return null;

    Map<String, dynamic>? best;
    var bestScore = -999;

    final targetTitle = _normCompare(meta.splitTitle ?? meta.title);

    for (final r in results) {
      final m = r as Map<String, dynamic>;
      final synced = (m['syncedLyrics'] as String?)?.trim() ?? '';
      final plain = (m['plainLyrics'] as String?)?.trim() ?? '';
      if (synced.isEmpty && plain.isEmpty) continue;

      final candDur = (m['duration'] as num?)?.round() ?? 0;
      final candTitle = _normCompare(m['trackName'] as String? ?? '');
      final candArtist = m['artistName'] as String? ?? '';

      // Hard Gate 1: strict <= 6s for synced lyrics so intro/outro never drifts.
      var durDiff = 0;
      if (durationSec > 0) {
        if (candDur <= 0) continue;
        durDiff = (candDur - durationSec).abs();
        if (durDiff > 6) continue;
      }

      // Hard Gate 2: at least one extracted artist must match LRCLIB's artistName.
      if (!_artistMatchesCandidate(candArtist, meta.artistHints)) {
        continue;
      }

      final titleMatches = targetTitle.isNotEmpty &&
          (candTitle.contains(targetTitle) || targetTitle.contains(candTitle));

      // Only accept syncedLyrics when duration matches tightly (<= 6s).
      final allowSynced = synced.isNotEmpty &&
          (durationSec <= 0 || (candDur > 0 && durDiff <= 6));
      if (!allowSynced && plain.isEmpty) continue;

      var score = allowSynced ? 95 : 20;
      if (durationSec > 0) {
        score += (30 - durDiff * 4);
      }
      if (titleMatches) {
        score += 30;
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

    if (best == null) return null;
    final synced = (best['syncedLyrics'] as String?)?.trim() ?? '';
    final plain = (best['plainLyrics'] as String?)?.trim() ?? '';
    final bestDur = (best['duration'] as num?)?.round() ?? 0;
    final bestDiff = (durationSec > 0 && bestDur > 0)
        ? (bestDur - durationSec).abs()
        : 0;
    final allowBestSynced = synced.isNotEmpty &&
        (durationSec <= 0 || (bestDur > 0 && bestDiff <= 6));
    if (allowBestSynced) return synced;
    return plain.isNotEmpty ? plain : null;
  }

  /// Extracts real timed captions from YouTube's InnerTube player API (`fmt=json3`)
  /// and converts them into standard `[mm:ss.xx]` LRC lines.
  Future<String?> _fetchFromYouTubeCaptions(
    String videoId, {
    required bool wantSpanish,
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse(
              'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'User-Agent': _userAgent,
              'Origin': 'https://www.youtube.com',
            },
            body: jsonEncode({
              'videoId': videoId,
              'context': {
                'client': {
                  'clientName': 'WEB',
                  'clientVersion': '2.20250101.00.00',
                  'hl': wantSpanish ? 'es' : 'en',
                },
              },
            }),
          )
          .timeout(_httpTimeout);
      if (resp.statusCode != 200) return null;

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final captions = data['captions'] as Map<String, dynamic>?;
      final renderer =
          captions?['playerCaptionsTracklistRenderer'] as Map<String, dynamic>?;
      final tracks = renderer?['captionTracks'] as List<dynamic>?;
      if (tracks == null || tracks.isEmpty) return null;

      // Prefer manual (non-ASR) captions; prioritize Spanish if requested.
      Map<String, dynamic>? chosen;
      var bestRank = -1;
      for (final item in tracks) {
        final tr = item as Map<String, dynamic>;
        final url = tr['baseUrl'] as String?;
        if (url == null || url.isEmpty) continue;
        final kind = (tr['kind'] as String?) ?? '';
        final lang = ((tr['languageCode'] as String?) ?? '').toLowerCase();
        var rank = kind == 'asr' ? 1 : 10;
        if (wantSpanish && lang.startsWith('es')) {
          rank += 5;
        } else if (!wantSpanish && (lang.startsWith('es') || lang.startsWith('en'))) {
          rank += 3;
        }
        if (rank > bestRank) {
          bestRank = rank;
          chosen = tr;
        }
      }
      if (chosen == null) return null;

      final baseUrl = chosen['baseUrl'] as String;
      final sep = baseUrl.contains('?') ? '&' : '?';
      final capResp = await http
          .get(
            Uri.parse('$baseUrl${sep}fmt=json3'),
            headers: const {'User-Agent': _userAgent},
          )
          .timeout(_httpTimeout);
      if (capResp.statusCode != 200) return null;

      final capJson = jsonDecode(capResp.body) as Map<String, dynamic>;
      final events = capJson['events'] as List<dynamic>?;
      if (events == null || events.isEmpty) return null;

      final noiseRe = RegExp(
        r'^[\[\(\♪♫\s]*(music|música|musica|applause|aplausos|instrumental|laughter|risas|cheering)[\]\)\♪♫\s]*$',
        caseSensitive: false,
      );
      final buf = StringBuffer();
      var validLines = 0;

      for (final ev in events) {
        final m = ev as Map<String, dynamic>;
        final startMs = (m['tStartMs'] as num?)?.toInt();
        final segs = m['segs'] as List<dynamic>?;
        if (startMs == null || segs == null || segs.isEmpty) continue;

        final text = segs
            .map((s) => (s as Map<String, dynamic>)['utf8'] as String? ?? '')
            .join()
            .replaceAll('\n', ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (text.isEmpty || text.length < 2 || noiseRe.hasMatch(text)) continue;

        final totalSec = startMs ~/ 1000;
        final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
        final secs = (totalSec % 60).toString().padLeft(2, '0');
        final cs = ((startMs % 1000) ~/ 10).toString().padLeft(2, '0');
        buf.writeln('[$mins:$secs.$cs] $text');
        validLines++;
      }

      if (validLines < 4) return null;
      return buf.toString().trim();
    } catch (e) {
      debugPrint('[CARLITOS_LYRICS] yt captions error: $e');
      return null;
    }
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
