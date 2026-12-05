import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'eq_sheet.dart';
import 'lyrics_view.dart';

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
        if (t.useAmbientBlur && track != null)
          Positioned.fill(
            child: RepaintBoundary(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Opacity(
                  opacity: 0.24,
                  child: CachedNetworkImage(
                    imageUrl: track.thumbnailUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  t.bg.withValues(alpha: t.useAmbientBlur ? 0.55 : 1.0),
                  t.bg.withValues(alpha: 0.94),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                // Top telemetry & mode toggles
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: t.surface.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        pillText,
                        style: t.monoFont(TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: t.secondary,
                        )),
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Ecualizador y Normalización',
                          onPressed: () => showEqualizerSheet(context, audio),
                          icon: Icon(
                            Icons.graphic_eq_rounded,
                            color: audio.eqEnabled ? t.primary : t.textPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: _showLyrics ? 'Ver carátula' : 'Ver letras y traducción',
                          onPressed: () => setState(() => _showLyrics = !_showLyrics),
                          icon: Icon(
                            Icons.lyrics_rounded,
                            color: _showLyrics ? t.primary : t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Main Stage: Artwork OR Synced Lyrics
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeOutCubic,
                    child: _showLyrics
                        ? LyricsView(key: const ValueKey('lyrics'), audio: audio)
                        : _buildArtworkStage(t, audio),
                  ),
                ),
                const SizedBox(height: 12),
                // Track Title & Artist
                if (track != null) ...[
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
                          textAlign: TextAlign.center,
                          style: t.headingFont(TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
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
                    style: t.bodyFont(TextStyle(fontSize: 14, color: t.textMuted)),
                  ),
                  if (audio.lastError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      audio.lastError!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: t.monoFont(const TextStyle(fontSize: 11, color: Colors.redAccent)),
                    ),
                  ],
                ] else
                  Text(
                    'Elige una canción o presiona Mezclar',
                    style: t.bodyFont(TextStyle(fontSize: 15, color: t.textMuted)),
                  ),
                const SizedBox(height: 14),
                // Seek Bar (isolated ValueListenableBuilder so ticks never rebuild the whole UI)
                ValueListenableBuilder<Duration>(
                  valueListenable: audio.positionNotifier,
                  builder: (context, pos, _) {
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: t.id == AppThemeId.minimalista ? 2.5 : 4,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          ),
                          child: Slider(
                            value: audio.duration.inMilliseconds > 0
                                ? pos.inMilliseconds
                                    .clamp(0, audio.duration.inMilliseconds)
                                    .toDouble()
                                : 0.0,
                            max: audio.duration.inMilliseconds > 0
                                ? audio.duration.inMilliseconds.toDouble()
                                : 1.0,
                            activeColor: t.primary,
                            inactiveColor: t.surfaceHigh,
                            onChanged: (v) => audio.seek(Duration(milliseconds: v.round())),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _fmt(pos),
                                style: t.monoFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                              ),
                              Text(
                                _fmt(audio.duration),
                                style: t.monoFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                // Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 24,
                      tooltip: 'Mezclar cola',
                      onPressed: audio.shuffleQueue,
                      icon: Icon(Icons.shuffle_rounded, color: t.textMuted),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      iconSize: 36,
                      onPressed: audio.previous,
                      icon: Icon(Icons.skip_previous_rounded, color: t.textPrimary),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: track == null
                          ? () => audio.playAt(0)
                          : audio.togglePlayPause,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: t.primary.withValues(alpha: 0.35),
                              blurRadius: 18,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: audio.isBuffering
                            ? Padding(
                                padding: const EdgeInsets.all(18),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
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
                    const SizedBox(width: 16),
                    IconButton(
                      iconSize: 36,
                      onPressed: audio.next,
                      icon: Icon(Icons.skip_next_rounded, color: t.textPrimary),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      iconSize: 24,
                      tooltip: 'Letras y Traducción',
                      onPressed: () => setState(() => _showLyrics = !_showLyrics),
                      icon: Icon(
                        Icons.translate_rounded,
                        color: _showLyrics ? t.primary : t.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildArtworkStage(AppThemeTokens t, AudioController audio) {
    final track = audio.currentTrack;
    return Center(
      child: AnimatedScale(
        scale: audio.isPlaying ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340, maxHeight: 340),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(t.cardRadius * 1.4),
              border: Border.all(color: t.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 32,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(t.cardRadius * 1.4),
              child: track != null
                  ? HeroMode(
                      enabled: widget.enableHero,
                      child: Hero(
                        tag: 'art_${track.videoId}',
                        child: CachedNetworkImage(
                          imageUrl: track.thumbnailUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(
                            color: t.surface,
                            child: Icon(Icons.music_note_rounded, size: 72, color: t.textMuted),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      color: t.surface,
                      child: Icon(Icons.music_note_rounded, size: 72, color: t.primary),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
