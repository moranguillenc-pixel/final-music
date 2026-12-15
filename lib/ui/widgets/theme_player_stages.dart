import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'batman_hud_widgets.dart';
import 'nightwing_kinetic_widgets.dart';
import 'r6_tactical_widgets.dart';
import 'tactile_interactive.dart';
import 'wave1_comic_themes.dart';
import 'wave1_noir_energy_themes.dart';
import 'wave1_royal_velvet_themes.dart';
import 'wave2_mentalist_cafe_themes.dart';
import 'wave2_radio_gambler_themes.dart';
import 'wave2_romance_espionage_themes.dart';
import 'wave3_gyaru_stage_themes.dart';
import 'wave3_subway_sakura_themes.dart';
import 'wave3_winter_infirmary_themes.dart';

/// Routes each of the 21 character themes to its bespoke NowPlaying stage widget.
class ThemePlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final String pillText;
  final bool enableHero;

  const ThemePlayerStage({
    super.key,
    required this.tokens,
    required this.audio,
    required this.track,
    required this.pillText,
    this.enableHero = false,
  });

  @override
  Widget build(BuildContext context) {
    return switch (tokens.id) {
      AppThemeId.batman => BatmanPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.rainbowSix => R6TacticalPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.nightwing => NightwingKineticPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.spiderman => SpiderManPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.blackCat => BlackCatPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.goku => GokuPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.rogue => RoguePlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.catwoman => CatwomanPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.wonderWoman => WonderWomanPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.floresMarchitas => FloresMarchitasPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.farCry5 => FarCryPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.adaWong => AdaWongPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.nick => NickPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.patrickJane => PatrickJanePlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.akane => AkanePlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.marin => MarinPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.zoey => ZoeyPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.alya => AlyaPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.haimiya => HaimiyaPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.shinHaein => ShinHaeinPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
      AppThemeId.waguri => WaguriPlayerStage(
          tokens: tokens,
          audio: audio,
          track: track,
          enableHero: enableHero,
        ),
    };
  }
}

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
            // Octagonal tactical button
            return ClipPath(
              clipper: _DiamondBevelClipper(cut: 0.24),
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
            // Comic rectangular button with hard offset shadow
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
            // Sharp 0px noir square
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
            // Soft outlined botanical circle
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
            // Rotated 45° jewel diamond (inner counter-rotated)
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
            // Rounded tactical rectangle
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
            // Radiant circle with outer accent ring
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

// ---------------------------------------------------------------------------
// Custom Clippers & Painters for the 12 thematic player stages
// ---------------------------------------------------------------------------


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
