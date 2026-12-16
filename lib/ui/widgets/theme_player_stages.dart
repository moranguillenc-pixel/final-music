import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

/// Shared themed Play/Pause button used by [NowPlayingPanel].
class ThemedPlayButton extends StatelessWidget {
  final AppThemeTokens tokens;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;

  const ThemedPlayButton({
    super.key,
    required this.tokens,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final iconColor = t.id == AppThemeId.floresMarchitas ? t.primary : t.bg;
    final inner = isBuffering
        ? Padding(
            padding: const EdgeInsets.all(18),
            child: CircularProgressIndicator(strokeWidth: 2.6, color: iconColor),
          )
        : AnimatedPlayPauseIcon(isPlaying: isPlaying, size: 34, color: iconColor);

    return TactileInteractive(
      pressedScale: 0.90,
      onTap: onTap,
      builder: (_, pressed, hovered) {
        switch (t.id) {
          case AppThemeId.batman:
          case AppThemeId.rainbowSix:
          case AppThemeId.nick:
            return ClipPath(
              clipper: const _DiamondBevelClipper(cut: 0.24),
              child: Container(
                width: 68,
                height: 68,
                color: t.primary,
                alignment: Alignment.center,
                child: inner,
              ),
            );
          case AppThemeId.spiderman:
          case AppThemeId.rogue:
          case AppThemeId.marin:
            return Container(
              width: 78,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.black, width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: t.secondary,
                    offset: pressed ? const Offset(1, 1) : const Offset(4, 4),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: inner,
            );
          case AppThemeId.blackCat:
          case AppThemeId.haimiya:
            return Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.primary,
                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
              child: inner,
            );
          case AppThemeId.floresMarchitas:
          case AppThemeId.alya:
            return Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: t.primary, width: 1.8),
              ),
              child: inner,
            );
          case AppThemeId.catwoman:
            return Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.primary,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: t.primary.withValues(alpha: 0.35),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Transform.rotate(
                  angle: -math.pi / 4,
                  child: inner,
                ),
              ),
            );
          case AppThemeId.nightwing:
          case AppThemeId.adaWong:
          case AppThemeId.farCry5:
          case AppThemeId.patrickJane:
          case AppThemeId.shinHaein:
          case AppThemeId.akane:
            return Container(
              width: 76,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: t.primary.withValues(alpha: pressed ? 0.5 : 0.34),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: inner,
            );
          case AppThemeId.goku:
          case AppThemeId.wonderWoman:
          case AppThemeId.zoey:
          case AppThemeId.waguri:
            return Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: t.secondary.withValues(alpha: 0.85),
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: t.primary.withValues(alpha: pressed ? 0.55 : 0.38),
                    blurRadius: 22,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: inner,
            );
        }
      },
    );
  }
}

class _DiamondBevelClipper extends CustomClipper<Path> {
  final double cut;
  const _DiamondBevelClipper({this.cut = 0.22});

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final dx = w * cut;
    final dy = h * cut;
    return Path()
      ..moveTo(dx, 0)
      ..lineTo(w - dx, 0)
      ..lineTo(w, dy)
      ..lineTo(w, h - dy)
      ..lineTo(w - dx, h)
      ..lineTo(dx, h)
      ..lineTo(0, h - dy)
      ..lineTo(0, dy)
      ..close();
  }

  @override
  bool shouldReclip(covariant _DiamondBevelClipper oldClipper) =>
      oldClipper.cut != cut;
}
