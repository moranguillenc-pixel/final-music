import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/track_item.dart';

class DatabaseService {
  static const defaultPlaylistId = 'PLVevoCmFADZM';
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'carlitos_music.db');
    _db = await openDatabase(
      dbPath,
      version: 10,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE tracks (
            playlist_id TEXT NOT NULL,
            video_id TEXT NOT NULL,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            duration_seconds INTEGER NOT NULL DEFAULT 0,
            thumbnail_url TEXT NOT NULL,
            position INTEGER NOT NULL,
            local_path TEXT,
            loudness_db REAL,
            PRIMARY KEY (playlist_id, position)
          )
        ''');
        await database.execute(
          'CREATE INDEX idx_tracks_playlist ON tracks (playlist_id, position)',
        );
        await database.execute('''
          CREATE TABLE lyrics_cache (
            video_id TEXT PRIMARY KEY,
            lrc_raw TEXT NOT NULL,
            translated_json TEXT,
            lyrics_offset_ms INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await _createHistoryTable(database);
        await _createPlaylistsTable(database);
        await _createTrackGenresTable(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createHistoryTable(database);
        }
        if (oldVersion < 3) {
          try {
            await database.execute(
              'ALTER TABLE tracks ADD COLUMN loudness_db REAL',
            );
          } catch (e) {
            debugPrint('[CARLITOS_DB] loudness_db migration note: $e');
          }
        }
        if (oldVersion < 5) {
          // Recrear tabla tracks garantizando que loudness_db permita NULL
          // (versiones previas podían tener NOT NULL) preservando local_path y datos.
          await database.transaction((txn) async {
            await txn.execute('DROP TABLE IF EXISTS tracks_new');
            await txn.execute('''
              CREATE TABLE tracks_new (
                playlist_id TEXT NOT NULL,
                video_id TEXT NOT NULL,
                title TEXT NOT NULL,
                artist TEXT NOT NULL,
                duration_seconds INTEGER NOT NULL DEFAULT 0,
                thumbnail_url TEXT NOT NULL,
                position INTEGER NOT NULL,
                local_path TEXT,
                loudness_db REAL,
                PRIMARY KEY (playlist_id, position)
              )
            ''');
            await txn.execute('''
              INSERT INTO tracks_new (
                playlist_id, video_id, title, artist, duration_seconds,
                thumbnail_url, position, local_path, loudness_db
              )
              SELECT
                playlist_id, video_id, title, artist, duration_seconds,
                thumbnail_url, position, local_path,
                CASE WHEN loudness_db = 0.0 THEN NULL ELSE loudness_db END
              FROM tracks
            ''');
            await txn.execute('DROP TABLE tracks');
            await txn.execute('ALTER TABLE tracks_new RENAME TO tracks');
            await txn.execute(
              'CREATE INDEX IF NOT EXISTS idx_tracks_playlist ON tracks (playlist_id, position)',
            );
          });
        }
        if (oldVersion < 6) {
          await _createPlaylistsTable(database);
        }
        if (oldVersion < 7) {
          try {
            await database.execute(
              'ALTER TABLE lyrics_cache ADD COLUMN lyrics_offset_ms INTEGER NOT NULL DEFAULT 0',
            );
          } catch (e) {
            debugPrint('[CARLITOS_DB] lyrics_offset_ms migration note: $e');
          }
        }
        if (oldVersion < 8) {
          // Purge stale lyrics cached before strict artist + <=4s duration gates.
          await database.delete('lyrics_cache');
        }
        if (oldVersion < 9) {
          try {
            await database.execute(
              'ALTER TABLE listening_history ADD COLUMN synced INTEGER NOT NULL DEFAULT 0',
            );
          } catch (e) {
            debugPrint('[CARLITOS_DB] listening_history.synced migration note: $e');
          }
          try {
            await database.execute(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_history_unique ON listening_history (video_id, played_at)',
            );
          } catch (e) {
            debugPrint('[CARLITOS_DB] idx_history_unique migration note: $e');
          }
        }
        if (oldVersion < 10) {
          await _createTrackGenresTable(database);
        }
      },
      onOpen: (database) async {
        try {
          await _createPlaylistsTable(database);
          await _createTrackGenresTable(database);
          await database.execute(
            'CREATE INDEX IF NOT EXISTS idx_history_video ON listening_history (video_id)',
          );
          await database.execute(
            'CREATE INDEX IF NOT EXISTS idx_history_played_at ON listening_history (played_at DESC)',
          );
        } catch (e) {
          debugPrint('[CARLITOS_DB] index creation note: $e');
        }
      },
    );
    return _db!;
  }

  Future<List<TrackItem>> loadTracks(String playlistId) async {
    final database = await db;
    if (playlistId == defaultPlaylistId) {
      await _fixKnockoffTracks(database);
    }
    var rows = await database.query(
      'tracks',
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'position ASC',
    );

    if (rows.isEmpty && playlistId == defaultPlaylistId) {
      await _seedDefaultPlaylist(database);
      rows = await database.query(
        'tracks',
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
        orderBy: 'position ASC',
      );
    }

    return rows.map(TrackItem.fromMap).toList();
  }

  Future<void> _fixKnockoffTracks(Database database) async {
    const replacements = {
      '0shyscsygEM': ('CVxMTl6cUSE', 'Gangnam Style (강남스타일)', 'PSY', 219),
      '9bZkp7q19f0': ('CVxMTl6cUSE', 'Gangnam Style (강남스타일)', 'PSY', 219),
      'qMCoV-BAYRQ': ('8dTmPIBNG4M', "Don't Stop The Party", 'Pitbull ft. TJR', 206),
      'i0vFid2tKbI': ('8dTmPIBNG4M', "Don't Stop The Party", 'Pitbull ft. TJR', 206),
      '6wSZgOmBWhU': ('NAHO25MmpYc', 'Billionaire (feat. Bruno Mars)', 'Travie McCoy ft. Bruno Mars', 211),
      '8aRor905cCw': ('NAHO25MmpYc', 'Billionaire (feat. Bruno Mars)', 'Travie McCoy ft. Bruno Mars', 211),
      '0b8qubOtLI8': ('Y7n5JX0zxSw', 'Gentleman', 'PSY', 194),
      'DxBm-P9f0k0': ('Y7n5JX0zxSw', 'Gentleman', 'PSY', 194),
      'UFTcbKqfDio': ('UMaCueVOCM4', 'Rain Over Me', 'Pitbull ft. Marc Anthony', 231),
      'SmM0653YvXU': ('UMaCueVOCM4', 'Rain Over Me', 'Pitbull ft. Marc Anthony', 231),
      'SxheNZc0ITk': ('C75J03JXz24', "Don't Stop The Music", 'Rihanna', 267),
      'yd8jh9QYfEs': ('C75J03JXz24', "Don't Stop The Music", 'Rihanna', 267),
      'QPxKoHetg9o': ('nwsewSMWIas', 'Mr. Saxobeat', 'Alexandra Stan', 195),
      'NJT0TgmukqY': ('e3atZ1OXfHU', 'I Need Your Love', 'Calvin Harris ft. Ellie Goulding', 235),
      'AtKZKl7Bgu0': ('e3atZ1OXfHU', 'I Need Your Love', 'Calvin Harris ft. Ellie Goulding', 235),
      'C7VIdZWVFaQ': ('zhyVUMUKGBE', 'Ayudar a Twilight a Ganar la Corona (Español Latino)', 'MLP Equestria Girls', 173),
      'CXsZS1C20vU': ('t7_wKm0DeCs', 'Hey Baby (Drop It To The Floor)', 'Pitbull ft. T-Pain', 234),
      'LefQdEMJP1I': ('t7_wKm0DeCs', 'Hey Baby (Drop It To The Floor)', 'Pitbull ft. T-Pain', 234),
      'ZHPYjql0M48': ('8OO1pOqRJkA', 'Rabiosa (Spanish Version)', 'Shakira ft. El Cata', 174),
      'gqdFnKcmOHk': ('8OO1pOqRJkA', 'Rabiosa (Spanish Version)', 'Shakira ft. El Cata', 174),
      'YsFE301fbdQ': ('T7lOP8v1ZCc', 'Ao to Kirameki (アオとキラメキ)', 'スピラ・スピカ', 235),
      'P3bXEiKlSR4': ('T7lOP8v1ZCc', 'Ao to Kirameki (アオとキラメキ)', 'スピラ・スピカ', 235),
    };
    const removals = ['s_DrhETBL_A', '16-jiyliWAA', 'iYv8Zi_AfwA', 'KSSUz74JHTg'];
    final batch = database.batch();
    for (final entry in replacements.entries) {
      final (newId, title, artist, dur) = entry.value;
      batch.update(
        'tracks',
        {
          'video_id': newId,
          'title': title,
          'artist': artist,
          'duration_seconds': dur,
          'thumbnail_url': 'https://i.ytimg.com/vi/$newId/hqdefault.jpg',
        },
        where: 'video_id = ?',
        whereArgs: [entry.key],
      );
    }
    for (final remId in removals) {
      batch.delete('tracks', where: 'video_id = ?', whereArgs: [remId]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> _seedDefaultPlaylist(Database database) async {
    try {
      final raw = await rootBundle.loadString('assets/yo_seed.json');
      final List<dynamic> items = jsonDecode(raw) as List<dynamic>;
      final batch = database.batch();
      for (final item in items) {
        final m = item as Map<String, dynamic>;
        batch.insert(
          'tracks',
          {
            'playlist_id': defaultPlaylistId,
            'video_id': m['videoId'],
            'title': m['title'] ?? 'Unknown',
            'artist': m['artist'] ?? '',
            'duration_seconds': m['duration'] ?? 0,
            'thumbnail_url': m['thumbnailUrl'] ?? '',
            'position': m['position'] ?? 0,
            'local_path': null,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('[CARLITOS_DB] _seedDefaultPlaylist failed: $e');
    }
  }

  Future<void> _createTrackGenresTable(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS track_genres (
        video_id TEXT PRIMARY KEY,
        genre TEXT NOT NULL
      )
    ''');
  }

  Future<Map<String, String>> loadCustomGenres() async {
    final d = await db;
    final rows = await d.query('track_genres');
    return {
      for (final r in rows)
        if ((r['video_id'] as String?) != null && (r['genre'] as String?) != null)
          r['video_id'] as String: r['genre'] as String,
    };
  }

  Future<void> setCustomGenre(String videoId, String? genre) async {
    final d = await db;
    if (genre == null || genre.trim().isEmpty) {
      await d.delete('track_genres', where: 'video_id = ?', whereArgs: [videoId]);
    } else {
      await d.insert(
        'track_genres',
        {'video_id': videoId, 'genre': genre.trim()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<Set<String>> loadSyncedLyricsVideoIds() async {
    final d = await db;
    final rows = await d.query('lyrics_cache', columns: ['video_id', 'lrc_raw']);
    final lrcRe = RegExp(r'\[\d{2}:\d{2}\.\d{2,3}\]');
    final out = <String>{};
    for (final r in rows) {
      final vid = r['video_id'] as String?;
      final raw = r['lrc_raw'] as String? ?? '';
      if (vid != null && lrcRe.hasMatch(raw)) {
        out.add(vid);
      }
    }
    return out;
  }

  Future<void> _createPlaylistsTable(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS playlists (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        thumbnail_url TEXT NOT NULL DEFAULT '',
        is_editable INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.insert(
      'playlists',
      {
        'id': defaultPlaylistId,
        'title': 'Yo',
        'thumbnail_url': '',
        'is_editable': 1,
        'created_at': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<PlaylistMeta>> loadPlaylists() async {
    final d = await db;
    final rows = await d.query(
      'playlists',
      orderBy: 'is_editable DESC, created_at ASC',
    );
    return rows.map(PlaylistMeta.fromMap).toList();
  }

  Future<void> upsertPlaylist(PlaylistMeta playlist) async {
    final d = await db;
    await d.insert(
      'playlists',
      playlist.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePlaylist(String playlistId) async {
    if (playlistId == defaultPlaylistId) return;
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('tracks', where: 'playlist_id = ?', whereArgs: [playlistId]);
      await txn.delete('playlists', where: 'id = ?', whereArgs: [playlistId]);
    });
  }

  Future<void> deleteTrackFromPlaylist(String playlistId, String videoId) async {
    final d = await db;
    await d.delete(
      'tracks',
      where: 'playlist_id = ? AND video_id = ?',
      whereArgs: [playlistId, videoId],
    );
  }

  Future<void> updateTrackDuration(String videoId, int durationSeconds) async {
    if (durationSeconds <= 0) return;
    final d = await db;
    await d.update(
      'tracks',
      {'duration_seconds': durationSeconds},
      where: 'video_id = ? AND (duration_seconds IS NULL OR duration_seconds <= 0)',
      whereArgs: [videoId],
    );
  }

  Future<void> saveTracks(String playlistId, List<TrackItem> tracks) async {
    final database = await db;
    await database.transaction((txn) async {
      // Preserve any existing local_path, duration_seconds, and loudness_db for this playlist_id only.
      final existing = await txn.query(
        'tracks',
        columns: ['video_id', 'local_path', 'duration_seconds', 'loudness_db'],
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );
      final localMap = <String, String>{};
      final durMap = <String, int>{};
      final loudMap = <String, double>{};
      for (final r in existing) {
        final vid = r['video_id'] as String;
        final lp = r['local_path'] as String?;
        if (lp != null && lp.isNotEmpty) localMap[vid] = lp;
        final dur = r['duration_seconds'] as int? ?? 0;
        if (dur > 0) durMap[vid] = dur;
        final ld = (r['loudness_db'] as num?)?.toDouble();
        if (ld != null) loudMap[vid] = ld;
      }

      await txn.delete('tracks', where: 'playlist_id = ?', whereArgs: [playlistId]);
      final batch = txn.batch();
      for (var i = 0; i < tracks.length; i++) {
        final raw = tracks[i];
        final t = raw.copyWith(
          position: i,
          localPath: raw.localPath ?? localMap[raw.videoId],
          durationSeconds: raw.durationSeconds > 0
              ? raw.durationSeconds
              : (durMap[raw.videoId] ?? 0),
          loudnessDb: raw.loudnessDb ?? loudMap[raw.videoId],
        );
        batch.insert('tracks', t.toMap(playlistId));
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> prependIncrementalTracks(
    String playlistId,
    List<TrackItem> newTracks,
  ) async {
    if (newTracks.isEmpty) return;
    final database = await db;
    await database.transaction((txn) async {
      final existing = await txn.query(
        'tracks',
        columns: const ['video_id'],
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );
      final existingIds = {
        for (final r in existing) r['video_id'] as String,
      };
      final seenNew = <String>{};
      final toInsert = <TrackItem>[];
      for (final t in newTracks) {
        if (!existingIds.contains(t.videoId) && seenNew.add(t.videoId)) {
          toInsert.add(t);
        }
      }
      if (toInsert.isEmpty) return;

      final offset = toInsert.length;
      // Two-phase negative-position shift avoids UNIQUE(playlist_id, position) collisions.
      await txn.rawUpdate(
        'UPDATE tracks SET position = -(position + 1 + ?) '
        'WHERE playlist_id = ? AND position >= 0',
        [offset, playlistId],
      );
      await txn.rawUpdate(
        'UPDATE tracks SET position = -position - 1 '
        'WHERE playlist_id = ? AND position < 0',
        [playlistId],
      );

      final batch = txn.batch();
      for (var i = 0; i < offset; i++) {
        batch.insert(
          'tracks',
          toInsert[i].copyWith(position: i).toMap(playlistId),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<bool> trackExists(String playlistId, String videoId) async {
    final d = await db;
    final rows = await d.query(
      'tracks',
      columns: const ['video_id'],
      where: 'playlist_id = ? AND video_id = ?',
      whereArgs: [playlistId, videoId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<TrackItem> insertTrackOptimistic(
    String playlistId,
    TrackItem track,
  ) async {
    final d = await db;
    final inserted = track.copyWith(position: 0);
    await d.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE tracks SET position = -(position + 2) '
        'WHERE playlist_id = ? AND position >= 0',
        [playlistId],
      );
      await txn.rawUpdate(
        'UPDATE tracks SET position = -position - 1 '
        'WHERE playlist_id = ? AND position < 0',
        [playlistId],
      );
      await txn.insert(
        'tracks',
        inserted.toMap(playlistId),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    return inserted;
  }

  Future<void> updateLocalPath(String videoId, String? localPath) async {
    final database = await db;
    await database.update(
      'tracks',
      {'local_path': localPath},
      where: 'video_id = ?',
      whereArgs: [videoId],
    );
  }

  Future<void> updateLoudnessDb(String videoId, double loudnessDb) async {
    final database = await db;
    await database.update(
      'tracks',
      {'loudness_db': loudnessDb},
      where: 'video_id = ?',
      whereArgs: [videoId],
    );
  }

  Future<(String?, List<String>?)> getCachedLyrics(String videoId) async {
    final database = await db;
    final rows = await database.query(
      'lyrics_cache',
      where: 'video_id = ?',
      whereArgs: [videoId],
    );
    if (rows.isEmpty) return (null, null);
    final raw = rows.first['lrc_raw'] as String?;
    if (raw == null || raw.trim().isEmpty) return (null, null);
    final transRaw = rows.first['translated_json'] as String?;
    List<String>? trans;
    if (transRaw != null) {
      trans = (jsonDecode(transRaw) as List<dynamic>).cast<String>();
    }
    return (raw, trans);
  }

  Future<void> _createHistoryTable(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS listening_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        video_id TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        thumbnail_url TEXT NOT NULL,
        seconds_listened INTEGER NOT NULL DEFAULT 0,
        played_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_history_played ON listening_history (played_at DESC)',
    );
    await database.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_history_unique ON listening_history (video_id, played_at)',
    );
  }

  Future<void> logListeningSession({
    required TrackItem track,
    required int secondsListened,
  }) async {
    if (secondsListened < 5) return;
    final database = await db;
    await database.insert('listening_history', {
      'video_id': track.videoId,
      'title': track.title,
      'artist': track.displayArtist,
      'thumbnail_url': track.thumbnailUrl,
      'seconds_listened': secondsListened,
      'played_at': DateTime.now().millisecondsSinceEpoch,
      'synced': 0,
    });
  }

  Future<List<Map<String, dynamic>>> getUnsyncedHistory({int limit = 200}) async {
    final database = await db;
    return database.query(
      'listening_history',
      where: 'synced = 0',
      orderBy: 'played_at ASC',
      limit: limit,
    );
  }

  Future<void> markHistorySynced(List<int> ids) async {
    if (ids.isEmpty) return;
    final database = await db;
    await database.transaction((txn) async {
      final batch = txn.batch();
      for (final id in ids) {
        batch.update(
          'listening_history',
          {'synced': 1},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<int> getLatestSyncedPlayedAt() async {
    final database = await db;
    final rows = await database.rawQuery(
      'SELECT MAX(played_at) AS max_ts FROM listening_history WHERE synced = 1',
    );
    if (rows.isEmpty) return 0;
    return (rows.first['max_ts'] as num?)?.toInt() ?? 0;
  }

  Future<int> mergeRemoteHistory(List<Map<String, dynamic>> remoteRows) async {
    if (remoteRows.isEmpty) return 0;
    final database = await db;
    var inserted = 0;
    await database.transaction((txn) async {
      for (final r in remoteRows) {
        final id = await txn.insert(
          'listening_history',
          {
            'video_id': r['video_id'],
            'title': r['title'],
            'artist': r['artist'],
            'thumbnail_url': r['thumbnail_url'],
            'seconds_listened': r['seconds_listened'],
            'played_at': r['played_at'],
            'synced': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (id > 0) inserted++;
      }
    });
    return inserted;
  }

  Future<String> _resolveDbPath() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'carlitos_music.db');
  }

  Future<List<String>> _backupCandidatePaths() async {
    const fileName = 'the_final_music_backup.db';
    if (Platform.isAndroid) {
      final candidates = <String>['/storage/emulated/0/Download/$fileName'];
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        candidates.add(p.join(ext.path, 'Download', fileName));
      }
      return candidates;
    }
    final dl = await getDownloadsDirectory();
    final home = Platform.environment['HOME'];
    return [
      if (dl != null) p.join(dl.path, fileName),
      if (home != null) p.join(home, 'Descargas', fileName),
      if (home != null) p.join(home, 'Downloads', fileName),
    ];
  }

  /// Exports a consistent copy of `carlitos_music.db` to Download/.
  Future<String> exportDatabaseBackup() async {
    final database = await db;
    try {
      await database.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {}
    final srcPath = await _resolveDbPath();
    final srcFile = File(srcPath);
    if (!await srcFile.exists()) {
      throw Exception('Base de datos local no encontrada');
    }

    Object? lastErr;
    for (final destPath in await _backupCandidatePaths()) {
      try {
        final destFile = File(destPath);
        await destFile.parent.create(recursive: true);
        await srcFile.copy(destPath);
        return destPath;
      } catch (e) {
        lastErr = e;
      }
    }
    throw Exception('No se pudo exportar copia: $lastErr');
  }

  /// Imports `the_final_music_backup.db` from Download/ after verifying SQLite header.
  Future<String> importDatabaseBackup() async {
    File? backupFile;
    for (final candidate in await _backupCandidatePaths()) {
      final f = File(candidate);
      if (await f.exists()) {
        backupFile = f;
        break;
      }
    }
    if (backupFile == null) {
      throw Exception('No se encontró the_final_music_backup.db en Download/');
    }

    final header = await backupFile.openRead(0, 16).fold<List<int>>(
      <int>[],
      (acc, chunk) => acc..addAll(chunk),
    );
    final magic = String.fromCharCodes(header.take(15));
    if (magic != 'SQLite format 3') {
      throw Exception('El archivo no es una base de datos SQLite válida');
    }

    if (_db != null) {
      await _db!.close();
      _db = null;
    }
    final destPath = await _resolveDbPath();
    await backupFile.copy(destPath);
    // Clean stale WAL/SHM sidecars if present
    for (final suffix in const ['-wal', '-shm']) {
      final sidecar = File('$destPath$suffix');
      if (await sidecar.exists()) {
        await sidecar.delete();
      }
    }
    // Re-open immediately to validate schema & run any pending migrations
    await db;
    return backupFile.path;
  }

  Future<List<WrappedSongStat>> getRecentTracks({int limit = 8}) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT video_id, title, artist, thumbnail_url,
             COUNT(*) AS plays,
             SUM(seconds_listened) AS total_sec,
             MAX(played_at) AS last_played
      FROM listening_history
      GROUP BY video_id
      ORDER BY last_played DESC
      LIMIT ?
    ''', [limit]);
    return rows
        .map((r) => WrappedSongStat(
              videoId: r['video_id'] as String,
              title: r['title'] as String,
              artist: r['artist'] as String,
              thumbnailUrl: r['thumbnail_url'] as String,
              plays: (r['plays'] as num).toInt(),
              seconds: (r['total_sec'] as num).toInt(),
            ))
        .toList();
  }

  /// Returns top [limit] most-listened video IDs ordered by total listening
  /// time and play count (used to warm the Wi-Fi-only disk cache).
  Future<List<String>> getTopVideoIds({int limit = 100}) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT video_id,
             SUM(seconds_listened) AS total_sec,
             COUNT(*) AS plays
      FROM listening_history
      GROUP BY video_id
      ORDER BY total_sec DESC, plays DESC
      LIMIT ?
    ''', [limit]);
    return rows.map((r) => r['video_id'] as String).toList();
  }

  Future<WrappedStats> getWrappedStats() async {
    final database = await db;
    final totals = await database.rawQuery('''
      SELECT
        COALESCE(SUM(seconds_listened), 0) AS total_sec,
        COUNT(*) AS total_plays,
        COUNT(DISTINCT video_id) AS unique_tracks,
        COUNT(DISTINCT artist) AS unique_artists
      FROM listening_history
    ''');

    final topSongsRows = await database.rawQuery('''
      SELECT video_id, title, artist, thumbnail_url,
             COUNT(*) AS plays,
             SUM(seconds_listened) AS total_sec
      FROM listening_history
      GROUP BY video_id
      ORDER BY total_sec DESC, plays DESC
      LIMIT 5
    ''');

    final topArtistsRows = await database.rawQuery('''
      SELECT artist,
             COUNT(*) AS plays,
             SUM(seconds_listened) AS total_sec
      FROM listening_history
      WHERE artist != '' AND artist != 'YouTube Music'
      GROUP BY artist
      ORDER BY total_sec DESC, plays DESC
      LIMIT 5
    ''');

    final hoursRows = await database.rawQuery(
      'SELECT played_at, seconds_listened FROM listening_history',
    );
    final hourBuckets = List<int>.filled(24, 0);
    for (final r in hoursRows) {
      final ms = r['played_at'] as int? ?? 0;
      final sec = r['seconds_listened'] as int? ?? 0;
      final hour = DateTime.fromMillisecondsSinceEpoch(ms).hour;
      hourBuckets[hour] += sec;
    }
    var peakHour = 20;
    var maxSec = -1;
    for (var h = 0; h < 24; h++) {
      if (hourBuckets[h] > maxSec) {
        maxSec = hourBuckets[h];
        peakHour = h;
      }
    }

    final row = totals.first;
    return WrappedStats(
      totalSeconds: (row['total_sec'] as num?)?.toInt() ?? 0,
      totalPlays: (row['total_plays'] as num?)?.toInt() ?? 0,
      uniqueTracks: (row['unique_tracks'] as num?)?.toInt() ?? 0,
      uniqueArtists: (row['unique_artists'] as num?)?.toInt() ?? 0,
      peakHour: peakHour,
      topSongs: topSongsRows
          .map((r) => WrappedSongStat(
                videoId: r['video_id'] as String,
                title: r['title'] as String,
                artist: r['artist'] as String,
                thumbnailUrl: r['thumbnail_url'] as String,
                plays: (r['plays'] as num).toInt(),
                seconds: (r['total_sec'] as num).toInt(),
              ))
          .toList(),
      topArtists: topArtistsRows
          .map((r) => WrappedArtistStat(
                artist: r['artist'] as String,
                plays: (r['plays'] as num).toInt(),
                seconds: (r['total_sec'] as num).toInt(),
              ))
          .toList(),
    );
  }

  Future<void> saveLyricsCache(
    String videoId,
    String lrcRaw, {
    List<String>? translations,
  }) async {
    final database = await db;
    await database.rawInsert(
      '''
      INSERT INTO lyrics_cache (video_id, lrc_raw, translated_json, lyrics_offset_ms)
      VALUES (?, ?, ?, 0)
      ON CONFLICT(video_id) DO UPDATE SET
        lrc_raw = excluded.lrc_raw,
        translated_json = excluded.translated_json
      ''',
      [
        videoId,
        lrcRaw,
        translations != null ? jsonEncode(translations) : null,
      ],
    );
  }

  Future<void> deleteLyricsCache(String videoId) async {
    final database = await db;
    await database.delete(
      'lyrics_cache',
      where: 'video_id = ?',
      whereArgs: [videoId],
    );
  }

  Future<int> getLyricsOffsetMs(String videoId) async {
    final database = await db;
    final rows = await database.query(
      'lyrics_cache',
      columns: ['lyrics_offset_ms'],
      where: 'video_id = ?',
      whereArgs: [videoId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['lyrics_offset_ms'] as num?)?.toInt() ?? 0;
  }

  Future<void> saveLyricsOffsetMs(String videoId, int offsetMs) async {
    final database = await db;
    await database.rawInsert(
      '''
      INSERT INTO lyrics_cache (video_id, lrc_raw, lyrics_offset_ms)
      VALUES (?, '', ?)
      ON CONFLICT(video_id) DO UPDATE SET
        lyrics_offset_ms = excluded.lyrics_offset_ms
      ''',
      [videoId, offsetMs],
    );
  }
}
