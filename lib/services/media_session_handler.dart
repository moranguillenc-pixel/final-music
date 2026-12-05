import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';

import '../models/track_item.dart';

class CarlitosAudioHandler extends BaseAudioHandler with SeekHandler {
  static const _widgetChannel = MethodChannel('com.carlitos.music/widget');

  Future<void> Function()? onPlay;
  Future<void> Function()? onPause;
  Future<void> Function()? onNext;
  Future<void> Function()? onPrevious;
  Future<void> Function(Duration)? onSeek;

  @override
  Future<void> play() async => onPlay?.call();

  @override
  Future<void> pause() async => onPause?.call();

  @override
  Future<void> skipToNext() async => onNext?.call();

  @override
  Future<void> skipToPrevious() async => onPrevious?.call();

  @override
  Future<void> seek(Duration position) async => onSeek?.call(position);

  void syncTrack(TrackItem track, Duration totalDuration) {
    mediaItem.add(MediaItem(
      id: track.videoId,
      title: track.title,
      artist: track.displayArtist,
      duration: totalDuration > Duration.zero
          ? totalDuration
          : Duration(seconds: track.durationSeconds),
      artUri: Uri.tryParse(track.thumbnailUrl),
    ));
    _updateAndroidWidget(track.title, track.displayArtist, playbackState.value.playing);
  }

  void syncState({
    required bool isPlaying,
    required bool isBuffering,
    required Duration position,
    TrackItem? track,
  }) {
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (isPlaying) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.playPause,
        MediaAction.skipToNext,
        MediaAction.skipToPrevious,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: isBuffering
          ? AudioProcessingState.buffering
          : AudioProcessingState.ready,
      playing: isPlaying,
      updatePosition: position,
    ));

    if (track != null) {
      _updateAndroidWidget(track.title, track.displayArtist, isPlaying);
    }
  }

  Future<void> _updateAndroidWidget(String title, String artist, bool isPlaying) async {
    if (!Platform.isAndroid) return;
    try {
      await _widgetChannel.invokeMethod('updateWidget', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
      });
    } catch (_) {
      // Widget update is best-effort
    }
  }
}
