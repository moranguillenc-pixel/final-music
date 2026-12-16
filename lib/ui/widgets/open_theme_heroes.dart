import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

enum OpenHeroStyle {
  /// Layout A — Edge-to-edge full-bleed, left-aligned (approved Alya style).
  airyLeft,

  /// Layout B — Edge-to-edge full-bleed, centered poster (approved Shin Hae-In / Batman style).
  cinemaCenter,
}

/// True edge-to-edge full-screen Home Hero for the 20 non-Batman themes.
/// Zero side margins, zero rounded card box: sharp full artwork at top that
/// fades smoothly into the blurred [ImmersionBackdrop] as the user scrolls down.
class OpenThemeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final OpenHeroStyle style;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const OpenThemeHero({
    super.key,
    required this.tokens,
    required this.audio,
    required this.style,
    required this.onPlayToggle,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;
    final slotIdx = audio.settings.bannerSlotIndex
        .clamp(0, imgs.isEmpty ? 0 : imgs.length - 1);
    final heroAsset = imgs.isNotEmpty ? imgs[slotIdx] : null;
    final heroHeight = (MediaQuery.sizeOf(context).height * 0.56).clamp(360.0, 470.0);
    final centered = style == OpenHeroStyle.cinemaCenter;
    final isItalic = t.id == AppThemeId.blackCat ||
        t.id == AppThemeId.floresMarchitas ||
        t.id == AppThemeId.shinHaein ||
        t.id == AppThemeId.waguri;

    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (heroAsset != null)
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.50, 0.78, 1.0],
                colors: [
                  Colors.black,
                  Colors.black,
                  Color(0x55000000),
                  Colors.transparent,
                ],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: Image.asset(
                heroAsset,
                fit: BoxFit.cover,
                alignment: _heroAlignmentFor(t.id),
                cacheWidth: 960,
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.36, 0.72, 1.0],
                colors: [
                  t.bg.withValues(alpha: 0.22),
                  Colors.transparent,
                  t.bg.withValues(alpha: 0.58),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 22,
            child: Column(
              crossAxisAlignment:
                  centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: t.bg.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: t.primary.withValues(alpha: 0.55),
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    audio.isPlaying ? '${t.heroTag} • LIVE' : t.heroTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.25,
                      color: t.secondary,
                    )),
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment:
                      centered ? Alignment.center : Alignment.centerLeft,
                  child: Text(
                    t.heroTitle,
                    textAlign: centered ? TextAlign.center : TextAlign.left,
                    style: t.headingFont(TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
                      height: 0.96,
                      letterSpacing: centered ? 1.4 : 0.4,
                      color: t.textPrimary,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          offset: const Offset(0, 3),
                          blurRadius: 12,
                        ),
                      ],
                    )),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  track != null
                      ? track.title
                      : '${audio.allTracks.length} temas sincronizados',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: centered ? TextAlign.center : TextAlign.left,
                  style: t.bodyFont(TextStyle(
                    fontSize: 12.5,
                    color: t.textMuted,
                  )),
                ),
                const SizedBox(height: 14),
                _pillActionRow(t, centered: centered),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillActionRow(AppThemeTokens t, {required bool centered}) {
    final playBtn = TactileInteractive(
      onTap: onPlayToggle,
      pressedScale: t.motion.pressedScale,
      duration: t.motion.duration,
      curve: t.motion.curve,
      builder: (_, pressed, _) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 26),
        decoration: BoxDecoration(
          color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: t.primary.withValues(alpha: 0.34),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedPlayPauseIcon(
              isPlaying: audio.isPlaying,
              size: 21,
              color: _onColor(t.primary),
            ),
            const SizedBox(width: 7),
            Text(
              audio.isPlaying ? 'Pausar' : 'Reproducir',
              style: t.bodyFont(TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _onColor(t.primary),
              )),
            ),
          ],
        ),
      ),
    );

    final secBtn = TactileInteractive(
      onTap: onShuffle,
      pressedScale: t.motion.pressedScale,
      duration: t.motion.duration,
      curve: t.motion.curve,
      builder: (_, pressed, _) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: (pressed ? t.surfaceHigh : t.bg).withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: t.textPrimary.withValues(alpha: 0.36),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              audio.isCurrentQueueLocked
                  ? Icons.lock_rounded
                  : Icons.shuffle_rounded,
              size: 17,
              color: t.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              audio.isCurrentQueueLocked ? 'Fija' : 'Mezclar',
              style: t.bodyFont(TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: t.textPrimary,
              )),
            ),
          ],
        ),
      ),
    );

    return Row(
      mainAxisAlignment:
          centered ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        playBtn,
        const SizedBox(width: 10),
        secBtn,
      ],
    );
  }

  Color _onColor(Color bg) {
    return bg.computeLuminance() > 0.45 ? const Color(0xFF0A0A0D) : Colors.white;
  }

  Alignment _heroAlignmentFor(AppThemeId id) {
    return switch (id) {
      AppThemeId.zoey => const Alignment(0, 0.08),
      AppThemeId.alya ||
      AppThemeId.wonderWoman ||
      AppThemeId.floresMarchitas ||
      AppThemeId.waguri ||
      AppThemeId.marin ||
      AppThemeId.haimiya =>
        const Alignment(0, -0.72),
      AppThemeId.nightwing ||
      AppThemeId.patrickJane ||
      AppThemeId.adaWong ||
      AppThemeId.catwoman =>
        const Alignment(0, -0.58),
      _ => const Alignment(0, -0.45),
    };
  }
}
