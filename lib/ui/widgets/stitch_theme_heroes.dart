import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'batman_hud_widgets.dart';
import 'nightwing_kinetic_widgets.dart';
import 'r6_tactical_widgets.dart';
import 'wave1_comic_themes.dart';
import 'wave1_noir_energy_themes.dart';
import 'wave1_royal_velvet_themes.dart';
import 'wave2_mentalist_cafe_themes.dart';
import 'wave2_radio_gambler_themes.dart';
import 'wave2_romance_espionage_themes.dart';
import 'wave3_gyaru_stage_themes.dart';
import 'wave3_subway_sakura_themes.dart';
import 'wave3_winter_infirmary_themes.dart';

/// Routes each of the 21 character themes to its bespoke Home Hero widget.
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
    return switch (tokens.id) {
      AppThemeId.batman => BatmanHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.rainbowSix => R6TacticalHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.nightwing => NightwingKineticHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.spiderman => SpiderManHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.rogue => RogueHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.blackCat => BlackCatHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.goku => GokuHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.catwoman => CatwomanHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.wonderWoman => WonderWomanHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.floresMarchitas => FloresMarchitasHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.adaWong => AdaWongHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.farCry5 => FarCryHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.nick => NickHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.patrickJane => PatrickJaneHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.akane => AkaneHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.marin => MarinHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.zoey => ZoeyHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.alya => AlyaHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.haimiya => HaimiyaHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.shinHaein => ShinHaeinHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
      AppThemeId.waguri => WaguriHomeHero(
          tokens: tokens,
          audio: audio,
          onPlayToggle: onPlayToggle,
          onShuffle: onShuffle,
        ),
    };
  }
}
