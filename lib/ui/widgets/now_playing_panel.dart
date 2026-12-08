import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'eq_sheet.dart';
import 'lyrics_view.dart';
import 'tactile_interactive.dart';
import 'waveform_seek_bar.dart';

class NowPlayingPanel extends StatefulWidget {
  final AudioController audio;
  final bool enableHero;

  const NowPlayingPanel({
    super.key,
    required this.audio,
    this.enableHero = false,
  });

  @override
  State<NowPlayingPanel> createState() => _NowPlayingPanelState();
}

class _NowPlayingPanelState extends State<NowPlayingPanel> {
  bool _showLyrics = false;

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Widget _buildAmbientBackdrop(AppThemeTokens t, String? thumbnailUrl, String? trackId) {
    // Isolated RepaintBoundary so the blur is only rasterized when the track
    // changes — never on positionNotifier ticks, button presses or lyrics scroll.
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: t.bg),
          if (thumbnailUrl != null && thumbnailUrl.isNotEmpty)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: ImageFiltered(
                key: ValueKey(trackId ?? thumbnailUrl),
                imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Transform.scale(
                  scale: 1.12,
                  child: CachedNetworkImage(
                    imageUrl: thumbnailUrl,
                    memCacheWidth: 120,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                  ),
                ),
              ),
            ),
          // Strong dark theme-tinted gradient (76% -> 85% -> 96%) keeps dark
          // tactical themes (Batman/Nightwing) crisp even with bright album art.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.52, 1.0],
                colors: [
                  t.bg.withValues(alpha: 0.76),
                  t.bg.withValues(alpha: 0.85),
                  t.bg.withValues(alpha: 0.96),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tactileIconControl({
    required IconData icon,
    required Color color,
    required double size,
    required VoidCallback onTap,
    String? tooltip,
    bool active = false,
    required AppThemeTokens t,
  }) {
    final child = TactileInteractive(
      onTap: onTap,
      pressedScale: 0.86,
      builder: (_, pressed, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? t.primary.withValues(alpha: 0.16)
              : (pressed || hovered)
                  ? t.surface.withValues(alpha: 0.55)
                  : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size, color: color),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip, child: child) : child;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final track = audio.currentTrack;

    final pillText = [
      audio.activeCodec,
      if (audio.normalizeLoudness) 'NORM',
      if (audio.eqEnabled) 'EQ',
    ].join(' • ');

    return Stack(
      children: [
        Positioned.fill(
          child: _buildAmbientBackdrop(t, track?.thumbnailUrl, track?.videoId),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Column(
              children: [
                // Top telemetry & mode toggles
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: t.surface.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: t.border.withValues(alpha: 0.75)),
                      ),
                      child: Text(
                        pillText,
                        style: t.monoFont(TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: t.secondary,
                          letterSpacing: 0.6,
                        )),
                      ),
                    ),
                    Row(
                      children: [
                        _tactileIconControl(
                          t: t,
                          icon: Icons.graphic_eq_rounded,
                          size: 22,
                          color: audio.eqEnabled ? t.primary : t.textPrimary,
                          active: audio.eqEnabled,
                          tooltip: 'Ecualizador y Normalización',
                          onTap: () => showEqualizerSheet(context, audio),
                        ),
                        const SizedBox(width: 4),
                        _tactileIconControl(
                          t: t,
                          icon: Icons.lyrics_rounded,
                          size: 22,
                          color: _showLyrics ? t.primary : t.textPrimary,
                          active: _showLyrics,
                          tooltip: _showLyrics ? 'Ver carátula' : 'Ver letras y traducción',
                          onTap: () => setState(() => _showLyrics = !_showLyrics),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Main Stage: Artwork <-> Synced Lyrics over the same ambient blur
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final scale = Tween<double>(begin: 0.96, end: 1.0).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: scale, child: child),
                      );
                    },
                    child: _showLyrics
                        ? LyricsView(key: const ValueKey('lyrics'), audio: audio)
                        : _buildArtworkStage(t, audio),
                  ),
                ),
                const SizedBox(height: 14),

                // Left-aligned Track Title & Artist (Mochy + Tactical hierarchy)
                SizedBox(
                  width: double.infinity,
                  child: track != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            HeroMode(
                              enabled: widget.enableHero,
                              child: Hero(
                                tag: 'title_${track.videoId}',
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.left,
                                    style: t.headingFont(TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: t.textPrimary,
                                    )),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              track.displayArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.left,
                              style: t.bodyFont(TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: t.textMuted,
                              )),
                            ),
                            if (audio.lastError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                audio.lastError!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.monoFont(const TextStyle(
                                  fontSize: 11,
                                  color: Colors.redAccent,
                                )),
                              ),
                            ],
                          ],
                        )
                      : Text(
                          'Elige una canción o presiona Mezclar',
                          style: t.bodyFont(TextStyle(fontSize: 15, color: t.textMuted)),
                        ),
                ),
                const SizedBox(height: 12),

                // Waveform Seek Bar (isolated ValueListenableBuilder + 48px touch area)
                ValueListenableBuilder<Duration>(
                  valueListenable: audio.positionNotifier,
                  builder: (context, pos, _) {
                    return Column(
                      children: [
                        WaveformSeekBar(
                          trackId: track?.videoId ?? 'idle',
                          position: pos,
                          duration: audio.duration,
                          activeColor: t.primary,
                          inactiveColor: t.textMuted.withValues(alpha: 0.28),
                          onSeek: audio.seek,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmt(pos),
                              style: t.monoFont(TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: t.textMuted,
                              )),
                            ),
                            Text(
                              _fmt(audio.duration),
                              style: t.monoFont(TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: t.textMuted,
                              )),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Tactile Playback Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _tactileIconControl(
                      t: t,
                      icon: Icons.shuffle_rounded,
                      size: 22,
                      color: t.textMuted,
                      tooltip: 'Mezclar cola',
                      onTap: audio.shuffleQueue,
                    ),
                    _tactileIconControl(
                      t: t,
                      icon: Icons.skip_previous_rounded,
                      size: 36,
                      color: t.textPrimary,
                      tooltip: 'Anterior',
                      onTap: audio.previous,
                    ),
                    TactileInteractive(
                      pressedScale: 0.90,
                      onTap: track == null
                          ? () => audio.playAt(0)
                          : audio.togglePlayPause,
                      builder: (_, pressed, hovered) => AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 68,
                        height: 68,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: t.primary.withValues(
                                alpha: pressed ? 0.50 : (hovered ? 0.42 : 0.34),
                              ),
                              blurRadius: pressed ? 24 : 20,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: audio.isBuffering
                            ? Padding(
                                padding: const EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.6,
                                  color: t.bg,
                                ),
                              )
                            : AnimatedPlayPauseIcon(
                                isPlaying: audio.isPlaying,
                                size: 36,
                                color: t.bg,
                              ),
                      ),
                    ),
                    _tactileIconControl(
                      t: t,
                      icon: Icons.skip_next_rounded,
                      size: 36,
                      color: t.textPrimary,
                      tooltip: 'Siguiente',
                      onTap: audio.next,
                    ),
                    _tactileIconControl(
                      t: t,
                      icon: Icons.translate_rounded,
                      size: 22,
                      color: _showLyrics ? t.primary : t.textMuted,
                      active: _showLyrics,
                      tooltip: 'Letras y Traducción',
                      onTap: () => setState(() => _showLyrics = !_showLyrics),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildArtworkStage(AppThemeTokens t, AudioController audio) {
    final track = audio.currentTrack;
    final artRadius = (t.cardRadius * 1.35).clamp(12.0, 22.0);
    return Center(
      key: const ValueKey('artwork'),
      child: AnimatedScale(
        scale: audio.isPlaying ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360, maxHeight: 360),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(artRadius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  blurRadius: 36,
                  spreadRadius: -4,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(artRadius),
              child: track != null
                  ? HeroMode(
                      enabled: widget.enableHero,
                      child: Hero(
                        tag: 'art_${track.videoId}',
                        child: CachedNetworkImage(
                          imageUrl: track.thumbnailUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: t.surface,
                            child: Icon(
                              Icons.music_note_rounded,
                              size: 72,
                              color: t.textMuted,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      color: t.surface,
                      child: Icon(
                        Icons.music_note_rounded,
                        size: 72,
                        color: t.primary,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
