import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/track_item.dart';

class RemotePlaybackState {
  final String videoId;
  final String title;
  final String artist;
  final String thumbnailUrl;
  final int positionMs;
  final bool isPlaying;
  final String deviceName;
  final DateTime updatedAt;

  const RemotePlaybackState({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.thumbnailUrl,
    required this.positionMs,
    required this.isPlaying,
    required this.deviceName,
    required this.updatedAt,
  });

  String get formattedPos {
    final totalSec = positionMs ~/ 1000;
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class CloudSyncService {
  static const _baseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://bfvnpsgjechgyuwnfrzr.supabase.co',
  );
  static const _anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJmdm5wc2dqZWNoZ3l1d25mcnpyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzOTc3MjYsImV4cCI6MjExMTk3MzcyNn0.7iABMdEqDjcsWHetxDGOMF7Ns0sxSOcZMx_EeD3EQ9Q',
  );
  static const _rowId = 'carlos_main';
  static final _validVideoIdRegex = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static const _allowedThumbHosts = {
    'i.ytimg.com',
    'img.youtube.com',
    'lh3.googleusercontent.com',
  };

  final http.Client _http = http.Client();

  String get deviceName => Platform.isAndroid ? 'Android' : 'CachyOS Linux';

  Map<String, String> get _headers => const {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_anonKey',
        'Content-Type': 'application/json',
        'Prefer': 'resolution=merge-duplicates',
      };

  static String _clampString(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  static String _sanitizeThumbnailUrl(String rawUrl, String videoId) {
    final fallback = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme != 'https') return fallback;
    if (!_allowedThumbHosts.contains(uri.host.toLowerCase())) return fallback;
    return uri.toString();
  }

  Future<void> pushPlaybackState({
    required TrackItem track,
    required Duration position,
    required bool isPlaying,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/rest/v1/playback_state');
      await _http
          .post(
            uri,
            headers: _headers,
            body: jsonEncode({
              'id': _rowId,
              'video_id': track.videoId,
              'title': track.title,
              'artist': track.displayArtist,
              'thumbnail_url': track.thumbnailUrl,
              'position_ms': position.inMilliseconds,
              'is_playing': isPlaying,
              'device_name': deviceName,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Offline-safe: ignore when traveling without signal
    }
  }

  Future<RemotePlaybackState?> fetchOtherDeviceState() async {
    try {
      final uri = Uri.parse('$_baseUrl/rest/v1/playback_state?id=eq.$_rowId&select=*');
      final resp = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return null;
      final list = jsonDecode(resp.body) as List<dynamic>;
      if (list.isEmpty) return null;

      final row = list.first as Map<String, dynamic>;
      final remoteDevice = row['device_name'] as String? ?? '';
      if (remoteDevice.isEmpty || remoteDevice == deviceName) return null;

      final videoId = (row['video_id'] as String? ?? '').trim();
      if (!_validVideoIdRegex.hasMatch(videoId)) return null;

      final updatedAt = DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      if (DateTime.now().toUtc().difference(updatedAt).inHours > 12) return null;

      final rawPosMs = (row['position_ms'] as num?)?.toInt() ?? 0;

      return RemotePlaybackState(
        videoId: videoId,
        title: _clampString(row['title'] as String? ?? '', 160),
        artist: _clampString(row['artist'] as String? ?? '', 120),
        thumbnailUrl: _sanitizeThumbnailUrl(row['thumbnail_url'] as String? ?? '', videoId),
        positionMs: rawPosMs < 0 ? 0 : rawPosMs,
        isPlaying: row['is_playing'] as bool? ?? false,
        deviceName: _clampString(remoteDevice, 60),
        updatedAt: updatedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> pushPlaylistOrder(String sortMode, List<String> videoIds) async {
    try {
      final uri = Uri.parse('$_baseUrl/rest/v1/playlist_sync');
      await _http
          .post(
            uri,
            headers: _headers,
            body: jsonEncode({
              'id': _rowId,
              'sort_mode': sortMode,
              'tracks_json': videoIds,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  Future<({String sortMode, List<String> videoIds})?> fetchPlaylistOrder() async {
    try {
      final uri = Uri.parse('$_baseUrl/rest/v1/playlist_sync?id=eq.$_rowId&select=*');
      final resp = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final list = jsonDecode(resp.body) as List<dynamic>;
      if (list.isEmpty) return null;
      final row = list.first as Map<String, dynamic>;
      final rawIds = row['tracks_json'] as List<dynamic>? ?? const [];
      final safeIds = rawIds
          .whereType<String>()
          .map((id) => id.trim())
          .where(_validVideoIdRegex.hasMatch)
          .toList();
      return (
        sortMode: _clampString(row['sort_mode'] as String? ?? 'oldest', 32),
        videoIds: safeIds,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> pushHistoryBatch(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return true;
    try {
      final payload = rows.map((r) {
        final vid = (r['video_id'] as String? ?? '').trim();
        return {
          'user_id': _rowId,
          'video_id': vid,
          'title': _clampString(r['title'] as String? ?? '', 160),
          'artist': _clampString(r['artist'] as String? ?? '', 120),
          'thumbnail_url': _sanitizeThumbnailUrl(
            r['thumbnail_url'] as String? ?? '',
            vid,
          ),
          'seconds_listened': (r['seconds_listened'] as num?)?.toInt() ?? 0,
          'played_at': (r['played_at'] as num?)?.toInt() ?? 0,
          'device_name': deviceName,
        };
      }).where((m) => _validVideoIdRegex.hasMatch(m['video_id'] as String)).toList();

      if (payload.isEmpty) return true;

      final uri = Uri.parse(
        '$_baseUrl/rest/v1/listening_history?on_conflict=user_id,video_id,played_at',
      );
      final resp = await _http
          .post(
            uri,
            headers: {
              ..._headers,
              'Prefer': 'resolution=ignore-duplicates',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchRemoteHistory({
    int sincePlayedAt = 0,
    int limit = 500,
  }) async {
    try {
      final uri = Uri.parse(
        '$_baseUrl/rest/v1/listening_history'
        '?user_id=eq.$_rowId&played_at=gt.$sincePlayedAt'
        '&order=played_at.asc&limit=$limit',
      );
      final resp = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return const [];
      final list = jsonDecode(resp.body) as List<dynamic>;
      final out = <Map<String, dynamic>>[];
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        final vid = (item['video_id'] as String? ?? '').trim();
        if (!_validVideoIdRegex.hasMatch(vid)) continue;
        final playedAt = (item['played_at'] as num?)?.toInt() ?? 0;
        if (playedAt <= 0) continue;
        out.add({
          'video_id': vid,
          'title': _clampString(item['title'] as String? ?? '', 160),
          'artist': _clampString(item['artist'] as String? ?? '', 120),
          'thumbnail_url': _sanitizeThumbnailUrl(
            item['thumbnail_url'] as String? ?? '',
            vid,
          ),
          'seconds_listened': (item['seconds_listened'] as num?)?.toInt() ?? 0,
          'played_at': playedAt,
        });
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  void dispose() => _http.close();
}
