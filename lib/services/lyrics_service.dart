import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/track_item.dart';
import 'database_service.dart';

class LyricsService {
  final DatabaseService _db;
  static final _lrcRegex = RegExp(r'^\[(\d{2}):(\d{2})\.(\d{2,3})\]\s*(.*)$');

  LyricsService(this._db);

  Future<List<LyricLine>> fetchLyrics(TrackItem track) async {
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

    final cleanTitle = _cleanQuery(track.title);
    final cleanArtist = _cleanQuery(track.artist);

    // Use track_name + artist_name when artist is known (prevents wrong-language matches like "F")
    final params = <String, String>{};
    if (cleanArtist.isNotEmpty && cleanArtist != 'YouTube Music') {
      params['track_name'] = cleanTitle;
      params['artist_name'] = cleanArtist;
    } else {
      params['q'] = cleanTitle;
    }

    var uri = Uri.https('lrclib.net', '/api/search', params);
    var resp = await http.get(uri, headers: {
      'User-Agent': 'CarlitosMusic/1.0 (Linux; Android)',
    }).timeout(const Duration(seconds: 6));

    List<dynamic> results = resp.statusCode == 200
        ? (jsonDecode(resp.body) as List<dynamic>)
        : const [];

    // Fallback to general query if structured search returned empty
    if (results.isEmpty && params.containsKey('track_name')) {
      uri = Uri.https('lrclib.net', '/api/search', {'q': '$cleanTitle $cleanArtist'});
      resp = await http.get(uri, headers: {
        'User-Agent': 'CarlitosMusic/1.0 (Linux; Android)',
      }).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        results = jsonDecode(resp.body) as List<dynamic>;
      }
    }

    if (results.isEmpty) return [];

    final wantSpanish = RegExp(
      r'(español|spanish|latino|fandub)',
      caseSensitive: false,
    ).hasMatch('${track.title} ${track.artist}');

    Map<String, dynamic>? chosen;
    if (wantSpanish) {
      for (final r in results) {
        final m = r as Map<String, dynamic>;
        final txt = '${m['syncedLyrics'] ?? ''} ${m['plainLyrics'] ?? ''}'.toLowerCase();
        if (txt.isNotEmpty &&
            RegExp(r'[áéíóúñ¿¡]|\b(que|como|para|por|con|una|todo|pero|amor)\b').hasMatch(txt)) {
          chosen = m;
          break;
        }
      }
    }
    if (chosen == null) {
      for (final r in results) {
        final m = r as Map<String, dynamic>;
        if ((m['syncedLyrics'] as String?)?.isNotEmpty == true) {
          chosen = m;
          break;
        }
      }
    }
    chosen ??= results.first as Map<String, dynamic>;

    final synced = chosen['syncedLyrics'] as String?;
    final plain = chosen['plainLyrics'] as String?;
    final raw = (synced != null && synced.isNotEmpty) ? synced : (plain ?? '');
    if (raw.isEmpty) return [];

    await _db.saveLyricsCache(track.videoId, raw);
    return _parseLrc(raw);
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

    // Translate all batches in parallel via POST (5x faster, never hits HTTP 414)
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
              .timeout(const Duration(seconds: 6));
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
        } catch (_) {}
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

  String _cleanQuery(String input) {
    return input
        .replaceAll(RegExp(r'\(.*?\)|\[.*?\]|【.*?】'), ' ')
        .replaceAll(RegExp(r'•.*$|\|.*$|@\S+'), ' ')
        .replaceAll(
          RegExp(
            r'\b(full size|official video|music video|m/v|audio|lyric video|español latino|spanish cover|cover español|topic)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[^\w\s\u00C0-\u024F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\x27-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
