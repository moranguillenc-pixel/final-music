import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'batman_hud_widgets.dart';
import 'open_theme_heroes.dart';

/// Routes Batman to its approved Blood Red & Bone cinema poster, and the other
/// 20 character themes to clean, box-free [OpenThemeHero] layouts (zero 3-photo
/// clutter boxes over the global immersion backdrop).
class StitchThemeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const StitchThemeHero({
    super.key,
    required this.tokens,
    required this.audio,
    required this.onPlayToggle,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    if (tokens.id == AppThemeId.batman) {
      return BatmanHomeHero(
        tokens: tokens,
        audio: audio,
        onPlayToggle: onPlayToggle,
        onShuffle: onShuffle,
      );
    }

    final style = switch (tokens.id) {
      // Layout A — Aire Total (approved Alya style: full-bleed, left-aligned)
      AppThemeId.alya ||
      AppThemeId.floresMarchitas ||
      AppThemeId.waguri ||
      AppThemeId.wonderWoman ||
      AppThemeId.adaWong ||
      AppThemeId.patrickJane =>
        OpenHeroStyle.airyLeft,

      // Layout C — Clean Portrait (1 straight vertical portrait, zero box)
      AppThemeId.blackCat ||
      AppThemeId.rogue ||
      AppThemeId.spiderman ||
      AppThemeId.marin ||
      AppThemeId.catwoman ||
      AppThemeId.haimiya =>
        OpenHeroStyle.cleanPortrait,

      // Layout B — Cinema Center (Nightwing & action/stage themes)
      _ => OpenHeroStyle.cinemaCenter,
    };

    return OpenThemeHero(
      tokens: tokens,
      audio: audio,
      style: style,
      onPlayToggle: onPlayToggle,
      onShuffle: onShuffle,
    );
  }
}
