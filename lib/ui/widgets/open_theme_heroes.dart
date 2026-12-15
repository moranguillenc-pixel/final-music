import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

enum OpenHeroStyle {
  /// Layout A — Aire Total left-aligned (approved Alya style: zero boxes, full breathing room).
  airyLeft,

  /// Layout B — Clean Editorial centered cinema poster (approved Batman silhouette without duplicating Batman).
  cinemaCenter,

  /// Layout C — Single clean vertical portrait (polished Black Cat: straight, soft shadow, bold typography).
  cleanPortrait,
}

/// Clean, box-free Home Hero for the 20 non-Batman themes.
/// Works seamlessly over [ImmersionBackdrop] — never stacks 3-photo boxes on top
/// of the background artwork.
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
    return switch (style) {
      OpenHeroStyle.airyLeft => _buildAiryLeft(context),
      OpenHeroStyle.cinemaCenter => _buildCinemaCenter(context),
      OpenHeroStyle.cleanPortrait => _buildCleanPortrait(context),
    };
  }

  // ---------------------------------------------------------------------------
  // LAYOUT A: Aire Total (Alya approved — full-bleed, zero box, left-aligned)
  // ---------------------------------------------------------------------------
  Widget _buildAiryLeft(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 368,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgs.isNotEmpty)
              Image.asset(
                imgs[0],
                fit: BoxFit.cover,
                alignment: _heroAlignmentFor(t.id),
                cacheWidth: 900,
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.34, 0.72, 1.0],
                  colors: [
                    t.bg.withValues(alpha: 0.36),
                    Colors.transparent,
                    t.bg.withValues(alpha: 0.78),
                    t.bg.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t.bg.withValues(alpha: 0.70),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: t.primary.withValues(alpha: 0.55)),
                    ),
                    child: Text(
                      t.heroTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: t.secondary,
                      )),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      t.heroTitle,
                      style: t.headingFont(TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        height: 0.96,
                        color: t.textPrimary,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            offset: const Offset(0, 2),
                            blurRadius: 10,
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
                    style: t.bodyFont(TextStyle(
                      fontSize: 12.5,
                      color: t.textMuted,
                    )),
                  ),
                  const SizedBox(height: 14),
                  _pillActionRow(t, centered: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LAYOUT B: Cinema Center (clean full-bleed poster, centered title & pills)
  // ---------------------------------------------------------------------------
  Widget _buildCinemaCenter(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.50),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 348,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgs.isNotEmpty)
              Image.asset(
                imgs[0],
                fit: BoxFit.cover,
                alignment: _heroAlignmentFor(t.id),
                cacheWidth: 900,
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.40, 0.76, 1.0],
                  colors: [
                    t.bg.withValues(alpha: 0.28),
                    Colors.transparent,
                    t.bg.withValues(alpha: 0.80),
                    t.bg.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    audio.isPlaying ? '${t.heroTag} • LIVE' : t.heroTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: t.primary,
                    )),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t.heroTitle,
                      textAlign: TextAlign.center,
                      style: t.headingFont(TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        height: 0.98,
                        color: t.textPrimary,
                        shadows: [
                          Shadow(
                            color: t.primary.withValues(alpha: 0.40),
                            offset: const Offset(0, 3),
                            blurRadius: 14,
                          ),
                        ],
                      )),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    track != null
                        ? track.title
                        : '${audio.allTracks.length} pistas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: t.bodyFont(TextStyle(
                      fontSize: 12.5,
                      color: t.textMuted,
                    )),
                  ),
                  const SizedBox(height: 14),
                  _pillActionRow(t, centered: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LAYOUT C: Clean Portrait (1 straight vertical portrait, zero heavy box)
  // ---------------------------------------------------------------------------
  Widget _buildCleanPortrait(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;
    final isItalic = t.id == AppThemeId.blackCat || t.id == AppThemeId.floresMarchitas;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 138,
            height: 196,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: t.primary.withValues(alpha: 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: imgs.isNotEmpty
                ? Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: _heroAlignmentFor(t.id),
                    cacheWidth: 480,
                  )
                : ColoredBox(color: t.surface),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.heroTag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: t.primary,
                  )),
                ),
                const SizedBox(height: 6),
                Text(
                  t.heroTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.headingFont(TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
                    height: 0.98,
                    color: t.textPrimary,
                  )),
                ),
                const SizedBox(height: 6),
                Text(
                  track != null
                      ? track.title
                      : '${audio.allTracks.length} temas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyFont(TextStyle(
                    fontSize: 12,
                    color: t.textMuted,
                  )),
                ),
                const SizedBox(height: 16),
                _pillActionRow(t, centered: false, compact: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillActionRow(
    AppThemeTokens t, {
    required bool centered,
    bool compact = false,
  }) {
    final playBtn = TactileInteractive(
      onTap: onPlayToggle,
      pressedScale: t.motion.pressedScale,
      duration: t.motion.duration,
      curve: t.motion.curve,
      builder: (_, pressed, _) => Container(
        height: 48,
        padding: EdgeInsets.symmetric(horizontal: compact ? 18 : 24),
        decoration: BoxDecoration(
          color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: t.primary.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedPlayPauseIcon(
              isPlaying: audio.isPlaying,
              size: 20,
              color: _onColor(t.primary),
            ),
            const SizedBox(width: 6),
            Text(
              audio.isPlaying ? 'Pausar' : 'Reproducir',
              style: t.bodyFont(TextStyle(
                fontSize: compact ? 12.5 : 13,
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
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
        decoration: BoxDecoration(
          color: (pressed ? t.surfaceHigh : t.bg).withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: t.textPrimary.withValues(alpha: 0.38),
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
            if (!compact) ...[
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
