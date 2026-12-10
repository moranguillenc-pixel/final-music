class TrackItem {
  final String videoId;
  final String title;
  final String artist;
  final int durationSeconds;
  final String thumbnailUrl;
  final int position;
  final String? localPath;
  final double? loudnessDb;

  const TrackItem({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    required this.thumbnailUrl,
    required this.position,
    this.localPath,
    this.loudnessDb,
  });

  bool get isDownloaded => localPath != null && localPath!.isNotEmpty;

  String get displayArtist => artist.isNotEmpty ? artist : 'YouTube Music';

  String get formattedDuration {
    if (durationSeconds <= 0) return '--:--';
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  TrackItem copyWith({
    String? title,
    String? artist,
    int? durationSeconds,
    String? thumbnailUrl,
    int? position,
    String? localPath,
    bool clearLocalPath = false,
    double? loudnessDb,
  }) {
    return TrackItem(
      videoId: videoId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      position: position ?? this.position,
      localPath: clearLocalPath ? null : (localPath ?? this.localPath),
      loudnessDb: loudnessDb ?? this.loudnessDb,
    );
  }

  Map<String, dynamic> toMap(String playlistId) => {
        'playlist_id': playlistId,
        'video_id': videoId,
        'title': title,
        'artist': artist,
        'duration_seconds': durationSeconds,
        'thumbnail_url': thumbnailUrl,
        'position': position,
        'local_path': localPath,
        'loudness_db': loudnessDb,
      };

  factory TrackItem.fromMap(Map<String, dynamic> map) => TrackItem(
        videoId: map['video_id'] as String,
        title: map['title'] as String? ?? 'Unknown',
        artist: map['artist'] as String? ?? '',
        durationSeconds: map['duration_seconds'] as int? ?? 0,
        thumbnailUrl: map['thumbnail_url'] as String? ??
            'https://i.ytimg.com/vi/${map['video_id']}/hqdefault.jpg',
        position: map['position'] as int? ?? 0,
        localPath: map['local_path'] as String?,
        loudnessDb: (map['loudness_db'] as num?)?.toDouble(),
      );
}

class PlaylistMeta {
  final String id;
  final String title;
  final String thumbnailUrl;
  final bool isEditable;
  final int createdAt;

  const PlaylistMeta({
    required this.id,
    required this.title,
    this.thumbnailUrl = '',
    this.isEditable = false,
    this.createdAt = 0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'thumbnail_url': thumbnailUrl,
        'is_editable': isEditable ? 1 : 0,
        'created_at': createdAt,
      };

  factory PlaylistMeta.fromMap(Map<String, dynamic> map) => PlaylistMeta(
        id: map['id'] as String,
        title: map['title'] as String? ?? 'Playlist',
        thumbnailUrl: map['thumbnail_url'] as String? ?? '',
        isEditable: (map['is_editable'] as int? ?? 0) == 1,
        createdAt: map['created_at'] as int? ?? 0,
      );
}

class PlaylistSearchItem {
  final String playlistId;
  final String title;
  final String author;
  final String trackCountText;
  final String thumbnailUrl;

  const PlaylistSearchItem({
    required this.playlistId,
    required this.title,
    required this.author,
    required this.trackCountText,
    required this.thumbnailUrl,
  });
}

class ArtistMix {
  final String artist;
  final String subtitle;
  final String thumbnailUrl;
  final List<TrackItem> tracks;

  const ArtistMix({
    required this.artist,
    required this.subtitle,
    required this.thumbnailUrl,
    required this.tracks,
  });
}

class LyricLine {
  final Duration timestamp;
  final String text;
  final String? translation;

  const LyricLine({
    required this.timestamp,
    required this.text,
    this.translation,
  });

  LyricLine copyWith({String? translation}) => LyricLine(
        timestamp: timestamp,
        text: text,
        translation: translation ?? this.translation,
      );
}

class WrappedSongStat {
  final String videoId;
  final String title;
  final String artist;
  final String thumbnailUrl;
  final int plays;
  final int seconds;

  const WrappedSongStat({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.thumbnailUrl,
    required this.plays,
    required this.seconds,
  });

  int get minutes => (seconds / 60).ceil();
}

class WrappedArtistStat {
  final String artist;
  final int plays;
  final int seconds;

  const WrappedArtistStat({
    required this.artist,
    required this.plays,
    required this.seconds,
  });

  int get minutes => (seconds / 60).ceil();
}

class WrappedStats {
  final int totalSeconds;
  final int totalPlays;
  final int uniqueTracks;
  final int uniqueArtists;
  final int peakHour;
  final List<WrappedSongStat> topSongs;
  final List<WrappedArtistStat> topArtists;

  const WrappedStats({
    required this.totalSeconds,
    required this.totalPlays,
    required this.uniqueTracks,
    required this.uniqueArtists,
    required this.peakHour,
    required this.topSongs,
    required this.topArtists,
  });

  int get totalMinutes => (totalSeconds / 60).round();

  String get peakPeriodLabel {
    if (peakHour >= 5 && peakHour < 12) return 'Mañanero (${peakHour}:00)';
    if (peakHour >= 12 && peakHour < 18) return 'Tardes musicales (${peakHour}:00)';
    if (peakHour >= 18 && peakHour < 23) return 'Vibra nocturna (${peakHour}:00)';
    return 'Madrugada (${peakHour}:00)';
  }
}
