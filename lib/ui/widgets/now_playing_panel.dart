import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'audio_spectrum_visualizer.dart';
import 'editorial_vinyl_disc.dart';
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

  IconData _styleIcon(PlayerStyle style) => switch (style) {
        PlayerStyle.classic => Icons.view_agenda_rounded,
        PlayerStyle.spatialGlass => Icons.blur_on_rounded,
        PlayerStyle.editorialVinyl => Icons.album_rounded,
        PlayerStyle.spectrum => Icons.equalizer_rounded,
      };

  Widget _buildAmbientBackdrop(
    AppThemeTokens t,
    String? thumbnailUrl,
    String? trackId, {
    double topAlpha = 0.76,
    double midAlpha = 0.85,
    double bottomAlpha = 0.96,
  }) {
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
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.52, 1.0],
                colors: [
                  t.bg.withValues(alpha: topAlpha),
                  t.bg.withValues(alpha: midAlpha),
                  t.bg.withValues(alpha: bottomAlpha),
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
    double boxSize = 48,
  }) {
    final child = TactileInteractive(
      onTap: onTap,
      pressedScale: 0.86,
      builder: (_, pressed, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: boxSize,
        height: boxSize,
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

  Widget _buildCodecPill(
    AppThemeTokens t,
    String pillText, {
    bool frosted = false,
  }) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: t.surface.withValues(alpha: frosted ? 0.52 : 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: frosted
              ? Colors.white.withValues(alpha: 0.18)
              : t.border.withValues(alpha: 0.75),
        ),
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
    );

    if (!frosted) return content;

    // BackdropFilter scoped strictly to the small codec pill to protect GPU/battery.
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: content,
      ),
    );
  }

  Widget _buildTopActionButtons(
    AppThemeTokens t,
    AudioController audio,
    PlayerStyle style, {
    bool compact = false,
  }) {
    final box = compact ? 42.0 : 48.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tactileIconControl(
          t: t,
          boxSize: box,
          icon: _styleIcon(style),
          size: 20,
          color: t.textMuted,
          tooltip: 'Estilo: ${style.label} (tocar para cambiar)',
          onTap: () => audio.settings.cyclePlayerStyle(),
        ),
        const SizedBox(width: 2),
        _tactileIconControl(
          t: t,
          boxSize: box,
          icon: Icons.graphic_eq_rounded,
          size: 22,
          color: audio.eqEnabled ? t.primary : t.textPrimary,
          active: audio.eqEnabled,
          tooltip: 'Ecualizador y Normalización',
          onTap: () => showEqualizerSheet(context, audio),
        ),
        const SizedBox(width: 2),
        _tactileIconControl(
          t: t,
          boxSize: box,
          icon: Icons.lyrics_rounded,
          size: 22,
          color: _showLyrics ? t.primary : t.textPrimary,
          active: _showLyrics,
          tooltip: _showLyrics ? 'Ver carátula' : 'Ver letras y traducción',
          onTap: () => setState(() => _showLyrics = !_showLyrics),
        ),
      ],
    );
  }

  Widget _buildSeekSection(AppThemeTokens t, AudioController audio, TrackItem? track) {
    return ValueListenableBuilder<Duration>(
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
    );
  }

  Widget _buildPlaybackControls(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track, {
    bool roundedRectPlay = false,
  }) {
    return Row(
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
          onTap: track == null ? () => audio.playAt(0) : audio.togglePlayPause,
          builder: (_, pressed, hovered) => AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: roundedRectPlay ? 76 : 68,
            height: roundedRectPlay ? 60 : 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.primary,
              shape: roundedRectPlay ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: roundedRectPlay ? BorderRadius.circular(20) : null,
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
                    padding: const EdgeInsets.all(18),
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
    );
  }

  Widget _buildTitleBlock(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track, {
    bool editorial = false,
  }) {
    if (track == null) {
      return SizedBox(
        width: double.infinity,
        child: Text(
          'Elige una canción o presiona Mezclar',
          textAlign: editorial ? TextAlign.center : TextAlign.left,
          style: t.bodyFont(TextStyle(fontSize: 15, color: t.textMuted)),
        ),
      );
    }

    final titleStyle = editorial
        ? GoogleFonts.playfairDisplay(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            height: 1.15,
            color: t.textPrimary,
          )
        : t.headingFont(TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: t.textPrimary,
          ));

    final artistStyle = editorial
        ? t.monoFont(TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: t.textMuted,
          ))
        : t.bodyFont(TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: t.textMuted,
          ));

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment:
            editorial ? CrossAxisAlignment.center : CrossAxisAlignment.start,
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
                  textAlign: editorial ? TextAlign.center : TextAlign.left,
                  style: titleStyle,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            editorial ? track.displayArtist.toUpperCase() : track.displayArtist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: editorial ? TextAlign.center : TextAlign.left,
            style: artistStyle,
          ),
          if (audio.lastError != null) ...[
            const SizedBox(height: 6),
            Text(
              audio.lastError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: editorial ? TextAlign.center : TextAlign.left,
              style: t.monoFont(const TextStyle(
                fontSize: 11,
                color: Colors.redAccent,
              )),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stageSwitcher(Widget visualStage, AudioController audio) {
    return AnimatedSwitcher(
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
          : visualStage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;

    return AnimatedBuilder(
      animation: audio.settings,
      builder: (context, _) {
        final style = audio.settings.playerStyle;
        final track = audio.currentTrack;
        final pillText = [
          audio.activeCodec,
          if (audio.normalizeLoudness) 'NORM',
          if (audio.eqEnabled) 'EQ',
        ].join(' • ');

        return switch (style) {
          PlayerStyle.classic => _buildClassicLayout(t, audio, track, pillText, style),
          PlayerStyle.spatialGlass =>
            _buildSpatialGlassLayout(t, audio, track, pillText, style),
          PlayerStyle.editorialVinyl =>
            _buildEditorialVinylLayout(t, audio, track, pillText, style),
          PlayerStyle.spectrum => _buildSpectrumLayout(t, audio, track, pillText, style),
        };
      },
    );
  }

  // ---------------------------------------------------------------------------
  // STYLE 1: CLASSIC (original tactical layout preserved intact)
  // ---------------------------------------------------------------------------
  Widget _buildClassicLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: _buildCodecPill(t, pillText)),
                    _buildTopActionButtons(t, audio, style),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: _stageSwitcher(_buildArtworkStage(t, audio), audio),
                ),
                SizedBox(height: _showLyrics ? 8 : 14),
                _buildTitleBlock(t, audio, track),
                const SizedBox(height: 12),
                _buildSeekSection(t, audio, track),
                const SizedBox(height: 12),
                _buildPlaybackControls(t, audio, track),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STYLE 2: SPATIAL GLASS (full-bleed proportional art + floating codec pill + deck)
  // ---------------------------------------------------------------------------
  Widget _buildSpatialGlassLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
    final fullBleedArt = LayoutBuilder(
      key: const ValueKey('spatial_art'),
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            if (track != null)
              HeroMode(
                enabled: widget.enableHero,
                child: Hero(
                  tag: 'art_${track.videoId}',
                  child: CachedNetworkImage(
                    imageUrl: track.thumbnailUrl,
                    fit: BoxFit.cover,
                    width: constraints.maxWidth,
                    height: constraints.maxHeight,
                    errorWidget: (_, _, _) => Container(
                      color: t.surface,
                      child: Icon(
                        Icons.music_note_rounded,
                        size: 76,
                        color: t.textMuted,
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                color: t.surface,
                child: Icon(
                  Icons.music_note_rounded,
                  size: 76,
                  color: t.primary,
                ),
              ),
            // Top subtle vignette for icon legibility + bottom smooth fade into t.bg
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.24, 0.65, 1.0],
                  colors: [
                    t.bg.withValues(alpha: 0.62),
                    Colors.transparent,
                    t.bg.withValues(alpha: 0.35),
                    t.bg,
                  ],
                ),
              ),
            ),
            // Floating frosted codec pill in bottom-left corner of the artwork
            Positioned(
              left: 16,
              bottom: 14,
              child: _buildCodecPill(t, pillText, frosted: true),
            ),
          ],
        );
      },
    );

    return Stack(
      children: [
        Positioned.fill(
          child: _buildAmbientBackdrop(
            t,
            track?.thumbnailUrl,
            track?.videoId,
            topAlpha: 0.82,
            midAlpha: 0.90,
            bottomAlpha: 0.98,
          ),
        ),
        Column(
          children: [
            // Proportional full-bleed top stage (artwork or synced lyrics)
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _showLyrics
                      ? SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 48, 16, 4),
                            child: LyricsView(
                              key: const ValueKey('lyrics'),
                              audio: audio,
                            ),
                          ),
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: fullBleedArt,
                        ),
                  // Floating top controls over the full-bleed artwork
                  SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: t.bg.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: t.border.withValues(alpha: 0.5),
                            ),
                          ),
                          child: _buildTopActionButtons(
                            t,
                            audio,
                            style,
                            compact: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Frosted Deck bottom panel using active theme tokens
            SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                decoration: BoxDecoration(
                  color: t.surface.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: t.border.withValues(alpha: 0.8)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.36),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildTitleBlock(t, audio, track),
                    const SizedBox(height: 10),
                    _buildSeekSection(t, audio, track),
                    const SizedBox(height: 10),
                    _buildPlaybackControls(
                      t,
                      audio,
                      track,
                      roundedRectPlay: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STYLE 3: EDITORIAL VINYL (spinning disc + serif typography on active theme)
  // ---------------------------------------------------------------------------
  Widget _buildEditorialVinylLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
    final vinylStage = Padding(
      key: const ValueKey('editorial_vinyl'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: EditorialVinylDisc(
        isPlaying: audio.isPlaying,
        thumbnailUrl: track?.thumbnailUrl,
        trackId: track?.videoId,
        primaryColor: t.primary,
        borderColor: t.border,
        surfaceColor: t.surface,
        textMutedColor: t.textMuted,
        enableHero: widget.enableHero,
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: _buildAmbientBackdrop(
            t,
            track?.thumbnailUrl,
            track?.videoId,
            topAlpha: 0.84,
            midAlpha: 0.91,
            bottomAlpha: 0.98,
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: _buildCodecPill(t, pillText)),
                    _buildTopActionButtons(t, audio, style),
                  ],
                ),
                SizedBox(height: _showLyrics ? 4 : 8),
                Expanded(
                  child: _stageSwitcher(vinylStage, audio),
                ),
                if (!_showLyrics) ...[
                  const SizedBox(height: 12),
                  // Editorial divider accent
                  Container(
                    width: 34,
                    height: 2,
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
                SizedBox(height: _showLyrics ? 8 : 12),
                _buildTitleBlock(t, audio, track, editorial: true),
                const SizedBox(height: 12),
                _buildSeekSection(t, audio, track),
                const SizedBox(height: 12),
                _buildPlaybackControls(t, audio, track),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STYLE 4: SPECTRUM (symmetric mirrored visualizer + compact artwork & controls)
  // ---------------------------------------------------------------------------
  Widget _buildSpectrumLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
    final brightAccent = Color.lerp(t.primary, Colors.white, 0.38) ?? t.primary;

    final spectrumStage = LayoutBuilder(
      key: const ValueKey('spectrum_stage'),
      builder: (context, constraints) {
        final vizHeight = (constraints.maxHeight * 0.72).clamp(130.0, 260.0);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AudioSpectrumVisualizer(
                isPlaying: audio.isPlaying,
                trackId: track?.videoId ?? 'idle',
                secondaryColor: t.secondary,
                primaryColor: t.primary,
                brightAccentColor: brightAccent,
                barCount: 40,
                height: vizHeight,
              ),
              const SizedBox(height: 10),
              Text(
                audio.isPlaying ? 'ESPECTRO ACTIVO' : 'EN PAUSA',
                style: t.monoFont(TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.0,
                  color: t.textMuted.withValues(alpha: 0.7),
                )),
              ),
            ],
          ),
        );
      },
    );

    return Stack(
      children: [
        Positioned.fill(
          child: _buildAmbientBackdrop(
            t,
            track?.thumbnailUrl,
            track?.videoId,
            topAlpha: 0.80,
            midAlpha: 0.89,
            bottomAlpha: 0.97,
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: _buildCodecPill(t, pillText)),
                    _buildTopActionButtons(t, audio, style),
                  ],
                ),
                SizedBox(height: _showLyrics ? 4 : 10),
                Expanded(
                  child: _stageSwitcher(spectrumStage, audio),
                ),
                SizedBox(height: _showLyrics ? 8 : 14),
                // Compact artwork + title/artist row below the spectrum
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 56,
                        height: 56,
                        color: t.surface,
                        child: track != null
                            ? HeroMode(
                                enabled: widget.enableHero,
                                child: Hero(
                                  tag: 'art_${track.videoId}',
                                  child: CachedNetworkImage(
                                    imageUrl: track.thumbnailUrl,
                                    memCacheWidth: 160,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, _, _) => Icon(
                                      Icons.music_note_rounded,
                                      color: t.textMuted,
                                    ),
                                  ),
                                ),
                              )
                            : Icon(Icons.music_note_rounded, color: t.primary),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: _buildTitleBlock(t, audio, track)),
                  ],
                ),
                const SizedBox(height: 12),
                _buildSeekSection(t, audio, track),
                const SizedBox(height: 12),
                _buildPlaybackControls(t, audio, track),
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
    final isBatman = t.id == AppThemeId.batman;
    final isSpider = t.id == AppThemeId.spiderman;
    final isRogue = t.id == AppThemeId.rogue;
    final artRadius = (isSpider || isRogue || isBatman)
        ? t.cardRadius
        : (t.cardRadius * 1.35).clamp(12.0, 22.0);

    final badgeText = isBatman
        ? 'BATCOMPUTER // CASE #1939'
        : isSpider
            ? 'ISSUE #1962 • SPIDER-SENSE'
            : isRogue
                ? 'DANGER ROOM • X-GENE'
                : null;

    final List<BoxShadow> artShadows = isSpider
        ? [
            BoxShadow(color: t.primary, offset: const Offset(6, 6), blurRadius: 0),
          ]
        : isRogue
            ? [
                BoxShadow(color: t.primary, offset: const Offset(6, 6), blurRadius: 0),
              ]
            : isBatman
                ? [
                    BoxShadow(
                      color: t.primary.withValues(alpha: 0.22),
                      blurRadius: 34,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.52),
                      blurRadius: 36,
                      spreadRadius: -4,
                      offset: const Offset(0, 18),
                    ),
                  ];

    final isStitchClassic = isBatman || isSpider || isRogue;
    final stageBody = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (badgeText != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: isSpider ? t.secondary : t.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(t.cardRadius),
                  border: Border.all(
                    color: isSpider ? t.border : t.border.withValues(alpha: 0.85),
                    width: (isSpider || isRogue) ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  badgeText,
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: isSpider ? t.bg : t.secondary,
                  )),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Flexible(
          child: AnimatedScale(
            scale: audio.isPlaying ? 1.0 : 0.94,
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 330, maxHeight: 330),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(artRadius),
                  border: Border.all(
                    color: (isSpider || isRogue)
                        ? t.border
                        : isBatman
                            ? t.secondary.withValues(alpha: 0.65)
                            : Colors.white.withValues(alpha: 0.12),
                    width: (isSpider || isRogue) ? 2.2 : 1.2,
                  ),
                  boxShadow: artShadows,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    (artRadius - ((isSpider || isRogue) ? 2.0 : 0.0))
                        .clamp(0.0, 22.0),
                  ),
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
        ),
      ],
    );

    if (!isStitchClassic) {
      return Center(key: const ValueKey('artwork'), child: stageBody);
    }

    return Center(
      key: const ValueKey('artwork'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
        decoration: BoxDecoration(
          color: t.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(
            color: t.border.withValues(alpha: (isSpider || isRogue) ? 0.95 : 0.75),
            width: (isSpider || isRogue) ? 2.0 : 1.0,
          ),
          gradient: isBatman
              ? RadialGradient(
                  center: const Alignment(0, -0.15),
                  radius: 0.95,
                  colors: [
                    t.primary.withValues(alpha: 0.16),
                    t.surface.withValues(alpha: 0.75),
                  ],
                )
              : null,
          boxShadow: (isSpider || isRogue)
              ? [
                  BoxShadow(
                    color: isSpider ? t.secondary : t.secondary,
                    offset: const Offset(4, 4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: stageBody,
      ),
    );
  }
}
