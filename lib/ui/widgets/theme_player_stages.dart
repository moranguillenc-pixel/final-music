import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

/// Renders the visual centerpiece (cover + character-specific framing & title)
/// for each of the 12 themes so every character has a distinct layout, geometry,
/// alignment, and typography — not just a color swap.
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

  Widget _coverImage({
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    if (track == null || track!.thumbnailUrl.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 48, color: tokens.textMuted),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      width: width,
      height: height,
      memCacheWidth: 640,
      fit: fit,
      placeholder: (_, __) => Container(color: tokens.surface),
      errorWidget: (_, __, ___) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 44, color: tokens.textMuted),
      ),
    );
    if (!enableHero) return img;
    return Hero(tag: 'cover_${track!.videoId}', child: img);
  }

  Widget _errorBanner({TextAlign align = TextAlign.left}) {
    if (audio.lastError == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        audio.lastError!,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: align,
        style: tokens.monoFont(const TextStyle(
          fontSize: 10.5,
          color: Colors.redAccent,
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (tokens.id) {
      AppThemeId.batman => _buildBatman(),
      AppThemeId.spiderman => _buildSpiderman(),
      AppThemeId.blackCat => _buildBlackCat(),
      AppThemeId.floresMarchitas => _buildFloresMarchitas(),
      AppThemeId.goku => _buildGoku(),
      AppThemeId.rogue => _buildRogue(),
      AppThemeId.farCry5 => _buildFarCry(),
      AppThemeId.adaWong => _buildAdaWong(),
      AppThemeId.nightwing => _buildNightwing(),
      AppThemeId.rainbowSix => _buildRainbowSix(),
      AppThemeId.catwoman => _buildCatwoman(),
      AppThemeId.wonderWoman => _buildWonderWoman(),
      AppThemeId.marin => _buildSpiderman(),
      AppThemeId.zoey => _buildGoku(),
      AppThemeId.nick => _buildRainbowSix(),
      AppThemeId.alya => _buildFloresMarchitas(),
      AppThemeId.patrickJane => _buildAdaWong(),
      AppThemeId.haimiya => _buildBlackCat(),
      AppThemeId.shinHaein => _buildNightwing(),
      AppThemeId.akane => _buildFarCry(),
      AppThemeId.waguri => _buildWonderWoman(),
    };
  }

  // 1. BATMAN — Split Batcomputer HUD: left tactical cover + right sonar telemetry card
  Widget _buildBatman() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.stitchPlayerBadge ?? 'BATCOMPUTER // CASE #1939',
          style: t.monoFont(TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: t.primary,
          )),
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: t.primary.withValues(alpha: 0.7), width: 1.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2.5),
                      child: _coverImage(width: double.infinity, height: double.infinity),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: t.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: t.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: audio.isPlaying ? t.primary : t.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'SONAR HUD',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.monoFont(TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: t.primary,
                              )),
                            ),
                          ),
                        ],
                      ),
                      Center(
                        child: CustomPaint(
                          size: const Size(54, 54),
                          painter: _SonarPainter(color: t.primary, active: audio.isPlaying),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            audio.activeCodec,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.monoFont(TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            )),
                          ),
                          Text(
                            audio.normalizeLoudness ? 'NORM: ON' : 'NORM: OFF',
                            style: t.monoFont(TextStyle(
                              fontSize: 8.5,
                              color: t.textMuted,
                            )),
                          ),
                          Text(
                            audio.eqEnabled ? 'EQ: ACTIVE' : 'EQ: FLAT',
                            style: t.monoFont(TextStyle(
                              fontSize: 8.5,
                              color: audio.eqEnabled ? t.primary : t.textMuted,
                            )),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 3),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(fontSize: 12, color: t.textMuted)),
        ),
        _errorBanner(),
      ],
    );
  }

  // 2. SPIDER-MAN — Tilted Daily Bugle comic splash + POW! badge + hard offset shadow
  Widget _buildSpiderman() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.rotate(
                  angle: -0.04,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: t.secondary,
                            offset: const Offset(6, 6),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: _coverImage(width: double.infinity, height: double.infinity),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -8,
                  right: -10,
                  child: Transform.rotate(
                    angle: 0.14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: t.primary,
                        border: Border.all(color: Colors.black, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black, offset: Offset(2, 2)),
                        ],
                      ),
                      child: Text(
                        audio.isPlaying ? 'THWIP!' : 'ISSUE #62',
                        style: GoogleFonts.bangers(
                          fontSize: 14,
                          letterSpacing: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: t.textPrimary,
            )),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: t.secondary,
            )),
          ),
        ),
        _errorBanner(),
      ],
    );
  }

  // 3. BLACK CAT — 35mm Noir Filmstrip with sprocket borders + 16:9 letterbox + pink lasers
  Widget _buildBlackCat() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              border: Border.all(color: t.primary.withValues(alpha: 0.5), width: 1),
            ),
            child: Row(
              children: [
                _filmSprockets(t.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(height: 1.2, color: t.primary.withValues(alpha: 0.7)),
                      const SizedBox(height: 8),
                      Flexible(
                        child: AspectRatio(
                          aspectRatio: 16 / 10,
                          child: _coverImage(
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(height: 1.2, color: t.primary.withValues(alpha: 0.7)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _filmSprockets(t.primary),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.bodoniModa(
            fontSize: 25,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            letterSpacing: 1.8,
            color: t.primary,
          )),
        ),
        _errorBanner(align: TextAlign.center),
      ],
    );
  }

  Widget _filmSprockets(Color accent) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(
        6,
        (_) => Container(
          width: 7,
          height: 11,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.25),
            border: Border.all(color: accent.withValues(alpha: 0.5), width: 0.8),
          ),
        ),
      ),
    );
  }

  // 4. FLORES MARCHITAS — Asymmetric petal-arch cover + poetic verse column + soft serif
  Widget _buildFloresMarchitas() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 6,
                child: AspectRatio(
                  aspectRatio: 0.92,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(48),
                        topRight: Radius.circular(10),
                        bottomRight: Radius.circular(48),
                        bottomLeft: Radius.circular(10),
                      ),
                      border: Border.all(color: t.primary.withValues(alpha: 0.45), width: 1.4),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(46),
                        topRight: Radius.circular(8),
                        bottomRight: Radius.circular(46),
                        bottomLeft: Radius.circular(8),
                      ),
                      child: _coverImage(width: double.infinity, height: double.infinity),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HERBARIO\nN° 04',
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 1.6,
                        color: t.secondary,
                      )),
                    ),
                    const SizedBox(height: 10),
                    Container(width: 24, height: 1, color: t.primary.withValues(alpha: 0.6)),
                    const SizedBox(height: 10),
                    Text(
                      '«Ecos suaves entre pétalos de otoño»',
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 15,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                        color: t.textPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.cormorantGaramond(
            fontSize: 27,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.bodyFont(TextStyle(
            fontSize: 13,
            fontStyle: FontStyle.italic,
            color: t.textMuted,
          )),
        ),
        _errorBanner(align: TextAlign.center),
      ],
    );
  }

  // 5. GOKU UI — Circular cover inside concentric Ki rings + skewed telemetry title banner
  Widget _buildGoku() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.infinite,
                    painter: _KiRingPainter(
                      primary: t.primary,
                      secondary: t.secondary,
                      active: audio.isPlaying,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: t.primary, width: 2.2),
                        boxShadow: [
                          BoxShadow(
                            color: t.primary.withValues(alpha: 0.42),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: _coverImage(width: double.infinity, height: double.infinity),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(-0.16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: t.surface.withValues(alpha: 0.85),
              border: Border(
                left: BorderSide(color: t.primary, width: 3.5),
                right: BorderSide(color: t.secondary.withValues(alpha: 0.6), width: 1.5),
              ),
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(0.16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track?.title ?? 'Sin pista activa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.headingFont(TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'KI SYNC • ${track?.displayArtist ?? 'Elige una canción'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: t.primary,
                    )),
                  ),
                ],
              ),
            ),
          ),
        ),
        _errorBanner(),
      ],
    );
  }

  // 6. ROGUE — 90s Trading Card border + vertical X-GENE power-bar meter + Bangers title
  Widget _buildRogue() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: t.primary, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: t.secondary,
                  offset: const Offset(5, 5),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: _coverImage(width: double.infinity, height: double.infinity),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 28,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'X',
                        style: GoogleFonts.bangers(
                          fontSize: 15,
                          color: t.primary,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(8, (i) {
                              final filled = audio.isPlaying ? i >= 2 : i >= 5;
                              return Container(
                                height: 7,
                                decoration: BoxDecoration(
                                  color: filled
                                      ? (i < 4 ? t.primary : t.secondary)
                                      : t.border.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                      Text(
                        '90s',
                        style: t.monoFont(TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: t.textMuted,
                        )),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 25,
              letterSpacing: 0.9,
              color: t.textPrimary,
            )),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.displayArtist ?? 'Elige una canción',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.primary,
            )),
          ),
        ),
        _errorBanner(),
      ],
    );
  }

  // 7. FAR CRY — ON AIR 104.5 FM bar + Cassette Deck with twin reels + FM dial scale
  Widget _buildFarCry() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: audio.isPlaying ? Colors.redAccent : t.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'ON AIR • 104.5 FM',
                  style: t.monoFont(TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: t.primary,
                    letterSpacing: 1.1,
                  )),
                ),
              ],
            ),
            Text(
              'TAPE SIDE A',
              style: t.monoFont(TextStyle(
                fontSize: 10,
                color: t.textMuted,
              )),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Flexible(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.border, width: 1.5),
            ),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: _coverImage(width: double.infinity, height: double.infinity),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(Icons.album_outlined, size: 20, color: t.primary),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '88   —   96   —   104.5   —   108 MHz',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.monoFont(TextStyle(
                            fontSize: 9,
                            color: t.textMuted,
                          )),
                        ),
                      ),
                    ),
                    Icon(Icons.album_outlined, size: 20, color: t.primary),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
            )),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.displayArtist ?? 'Elige una canción',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(fontSize: 11.5, color: t.secondary)),
          ),
        ),
        _errorBanner(),
      ],
    );
  }

  // 8. ADA WONG — Horizontal Split Classified Dossier (right-aligned text left + tall cover right)
  Widget _buildAdaWong() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'CLASSIFIED',
              style: t.monoFont(TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
                color: t.primary,
              )),
            ),
            Text(
              'FILE #RE4',
              style: t.monoFont(TextStyle(fontSize: 10, color: t.textMuted)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(width: 28, height: 2, color: t.primary),
                    const SizedBox(height: 12),
                    Text(
                      track?.title ?? 'Sin pista activa',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: t.headingFont(TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: t.textPrimary,
                      )),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: t.monoFont(TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.1,
                        color: t.secondary,
                      )),
                    ),
                    _errorBanner(align: TextAlign.right),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 5,
                child: AspectRatio(
                  aspectRatio: 0.78,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: t.primary, width: 2.5),
                        bottom: BorderSide(color: t.primary, width: 2.5),
                      ),
                    ),
                    child: _coverImage(width: double.infinity, height: double.infinity),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 9. NIGHTWING — Diagonal-clipped hero cover with glowing cyan seam + Exo 2 left-aligned title
  Widget _buildNightwing() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Stack(
            children: [
              ClipPath(
                clipper: _DiagonalBottomClipper(),
                child: _coverImage(width: double.infinity, height: double.infinity),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _DiagonalSeamPainter(color: t.primary),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'BLÜDHAVEN // PROTOCOL',
          style: t.monoFont(TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: t.primary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 2),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyFont(TextStyle(fontSize: 13.5, color: t.textMuted)),
        ),
        _errorBanner(),
      ],
    );
  }

  // 10. RAINBOW SIX — Tactical CAM-01 feed + 4 corner reticle brackets + 2-col status pills
  Widget _buildRainbowSix() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.fiber_manual_record, size: 10, color: t.primary),
                const SizedBox(width: 5),
                Text(
                  'REC // CAM-01',
                  style: t.monoFont(TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: t.primary,
                    letterSpacing: 1.2,
                  )),
                ),
              ],
            ),
            Text(
              'TEAM RAINBOW',
              style: t.monoFont(TextStyle(fontSize: 9.5, color: t.textMuted)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1.05,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _coverImage(width: double.infinity, height: double.infinity),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ReticleBracketsPainter(color: t.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(left: BorderSide(color: t.primary, width: 2.5)),
                ),
                child: Text(
                  'CODEC: ${audio.activeCodec}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(fontSize: 9.5, color: t.textPrimary)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(left: BorderSide(color: t.secondary, width: 2.5)),
                ),
                child: Text(
                  audio.eqEnabled ? 'EQ: ENGAGED' : 'NORM: ${audio.normalizeLoudness ? 'LOCKED' : 'OFF'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(fontSize: 9.5, color: t.secondary)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: t.textPrimary,
            )),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.displayArtist ?? 'Elige una canción',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
          ),
        ),
        _errorBanner(),
      ],
    );
  }

  // 11. CATWOMAN — Diamond/Octagon jewel-beveled cover + centered Syne title
  Widget _buildCatwoman() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(
                foregroundPainter: _OctagonBorderPainter(color: t.primary, strokeWidth: 2),
                child: ClipPath(
                  clipper: _DiamondBevelClipper(),
                  child: _coverImage(width: double.infinity, height: double.infinity),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            letterSpacing: 1.5,
            color: t.secondary,
          )),
        ),
        _errorBanner(align: TextAlign.center),
      ],
    );
  }

  // 12. WONDER WOMAN — Arched gold-bordered Themyscira cover + centered Cinzel title
  Widget _buildWonderWoman() {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '✦  THEMYSCIRA  ✦',
          style: t.monoFont(TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.2,
            color: t.secondary,
          )),
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.88,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(180),
                    bottom: Radius.circular(14),
                  ),
                  border: Border.all(color: t.secondary, width: 2.2),
                  boxShadow: [
                    BoxShadow(
                      color: t.secondary.withValues(alpha: 0.22),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(178),
                    bottom: Radius.circular(12),
                  ),
                  child: _coverImage(width: double.infinity, height: double.infinity),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.bodyFont(TextStyle(fontSize: 13, color: t.secondary)),
        ),
        _errorBanner(align: TextAlign.center),
      ],
    );
  }
}

/// Character-specific Play/Pause button geometry matching each of the 12 themes.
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

class _DiagonalBottomClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.84)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DiagonalSeamPainter extends CustomPainter {
  final Color color;
  const _DiagonalSeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height * 0.84),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _DiagonalSeamPainter oldDelegate) =>
      oldDelegate.color != color;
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

class _OctagonBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  const _OctagonBorderPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final path = const _DiamondBevelClipper().getClip(size);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _OctagonBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ReticleBracketsPainter extends CustomPainter {
  final Color color;
  const _ReticleBracketsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    const len = 18.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(Path()..moveTo(0, len)..lineTo(0, 0)..lineTo(len, 0), p);
    // Top-right
    canvas.drawPath(Path()..moveTo(w - len, 0)..lineTo(w, 0)..lineTo(w, len), p);
    // Bottom-left
    canvas.drawPath(Path()..moveTo(0, h - len)..lineTo(0, h)..lineTo(len, h), p);
    // Bottom-right
    canvas.drawPath(Path()..moveTo(w - len, h)..lineTo(w, h)..lineTo(w, h - len), p);
  }

  @override
  bool shouldRepaint(covariant _ReticleBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SonarPainter extends CustomPainter {
  final Color color;
  final bool active;
  const _SonarPainter({required this.color, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final ring = Paint()
      ..color = color.withValues(alpha: active ? 0.45 : 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(c, r, ring);
    canvas.drawCircle(c, r * 0.65, ring);
    canvas.drawCircle(c, r * 0.32, ring);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    canvas.drawCircle(
      c,
      3,
      Paint()..color = active ? color : color.withValues(alpha: 0.4),
    );
  }

  @override
  bool shouldRepaint(covariant _SonarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.active != active;
}

class _KiRingPainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final bool active;
  const _KiRingPainter({
    required this.primary,
    required this.secondary,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 4;

    final outer = Paint()
      ..color = secondary.withValues(alpha: active ? 0.55 : 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Dashed energy arc segments
    const segs = 12;
    const sweep = (math.pi * 2 / segs) * 0.6;
    for (int i = 0; i < segs; i++) {
      final start = (math.pi * 2 / segs) * i;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        sweep,
        false,
        outer,
      );
    }

    final inner = Paint()
      ..color = primary.withValues(alpha: active ? 0.6 : 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(c, r - 8, inner);
  }

  @override
  bool shouldRepaint(covariant _KiRingPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.active != active;
}
