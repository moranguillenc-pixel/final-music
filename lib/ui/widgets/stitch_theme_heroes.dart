import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

/// Bespoke Stitch-inspired Hero banners for Batman, Spider-Man, and Rogue X-Men.
/// Uses the user's curated 3-slot `galleryAssets` while sharing a single clean
/// playback callback contract with [HomeTab].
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
      AppThemeId.batman => _buildBatmanHero(context),
      AppThemeId.rainbowSix => _buildTacticalCamHero(
          cam1Label: 'CAM-01 // CAVEIRA',
          cam2Label: 'CAM-02 // MIRA',
          cam3Label: 'CAM-03 // ELA',
        ),
      AppThemeId.spiderman => _buildSpiderManHero(context),
      AppThemeId.rogue => _buildRogueHero(context),
      AppThemeId.blackCat => _buildBlackCatFilmstripHero(),
      AppThemeId.floresMarchitas => _buildPetalHerbariumHero(),
      AppThemeId.goku => _buildDiagonalEnergyHero(
          label1: 'ULTRA INSTINCT',
          label2: 'KI // 02',
          label3: 'AURA // 03',
          showGlow: true,
        ),
      AppThemeId.nightwing => _buildDiagonalEnergyHero(
          label1: 'BLÜDHAVEN',
          label2: 'NIGHT // 02',
          label3: 'WING // 03',
          showGlow: false,
        ),
      AppThemeId.adaWong => _buildEditorialGalleryHero(
          slot1Tag: 'DOSSIER 01',
          slot2Tag: 'EVIDENCE 02',
          slot3Tag: 'FILE 03',
          displayTitle: 'AGENTE EN\nSOMBRAS',
          diamondSlot1: false,
          align1: const Alignment(0, -0.55),
          align2: const Alignment(0, -0.82),
          align3: const Alignment(0, -0.55),
        ),
      AppThemeId.catwoman => _buildEditorialGalleryHero(
          slot1Tag: 'HEIST 01',
          slot2Tag: 'VELVET 02',
          slot3Tag: 'GOTHAM 03',
          displayTitle: 'GOTHAM\nVELVET',
          diamondSlot1: true,
          align1: const Alignment(0, -0.60),
          align2: const Alignment(0, -0.55),
          align3: const Alignment(0, -0.82),
        ),
      AppThemeId.wonderWoman => _buildImperialGalleryHero(),
      AppThemeId.farCry5 => _buildPostcardSagaHero(),
      AppThemeId.marin => _buildEditorialGalleryHero(
          slot1Tag: 'GYARU 01',
          slot2Tag: 'COSPLAY 02',
          slot3Tag: 'STUDIO 03',
          displayTitle: 'MARIN\nKITAGAWA',
          diamondSlot1: false,
          align1: const Alignment(0, -0.55),
          align2: const Alignment(0, -0.60),
          align3: const Alignment(0, -0.55),
        ),
      AppThemeId.zoey => _buildDiagonalEnergyHero(
          label1: 'HUNTR/X',
          label2: 'SHIN-KAL // 02',
          label3: 'ZOEY // 03',
          showGlow: true,
        ),
      AppThemeId.nick => _buildTacticalCamHero(
          cam1Label: 'SAFE // NICK',
          cam2Label: 'CAM-02 // L4D2',
          cam3Label: 'GAMBLER // 03',
        ),
      AppThemeId.alya => _buildPetalHerbariumHero(),
      AppThemeId.patrickJane => _buildEditorialGalleryHero(
          slot1Tag: 'CBI // 01',
          slot2Tag: 'RED JOHN 02',
          slot3Tag: 'CASE #03',
          displayTitle: 'PATRICK\nJANE',
          diamondSlot1: true,
          align1: const Alignment(0, -0.65),
          align2: const Alignment(0, -0.55),
          align3: const Alignment(0, -0.60),
        ),
      AppThemeId.haimiya => _buildBlackCatFilmstripHero(),
      AppThemeId.shinHaein => _buildDiagonalEnergyHero(
          label1: 'LAST TRAIN',
          label2: 'INDIE // 02',
          label3: 'HAE-IN // 03',
          showGlow: true,
        ),
      AppThemeId.akane => _buildPostcardSagaHero(),
      AppThemeId.waguri => _buildImperialGalleryHero(),
    };
  }

  String _subtitleText() {
    if (audio.currentTrack != null) {
      return 'En cola: ${audio.currentTrack!.title}';
    }
    return '${audio.allTracks.length} canciones sincronizadas';
  }

  // ---------------------------------------------------------------------------
  // BATMAN — Wayne Tech Visor (.bat-visor) + CAM-01/02/03 evidence strip
  // ---------------------------------------------------------------------------
  Widget _buildBatmanHero(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // CAM-01 Visor-clipped wide character showcase
          ClipPath(
            clipper: _BatVisorClipper(),
            child: Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: t.surfaceHigh,
                border: Border(top: BorderSide(color: t.secondary, width: 2)),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.70),
                    cacheWidth: 900,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          t.bg.withValues(alpha: 0.15),
                          t.bg.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 10,
                    child: _tagPill(t, 'CAM-01 // GOTHAM', t.secondary),
                  ),
                  Positioned(
                    top: 8,
                    right: 10,
                    child: Text(
                      'SYS.ONLINE',
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        color: t.primary,
                        letterSpacing: 1.2,
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // CAM-02 & CAM-03 twin forensic frames
          Row(
            children: [
              Expanded(
                child: _batmanCamTile(t, imgs[1], 'CAM-02', t.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _batmanCamTile(t, imgs[2], 'CAM-03', t.secondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.heroTag,
            style: t.monoFont(TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: t.secondary,
              letterSpacing: 1.2,
            )),
          ),
          const SizedBox(height: 2),
          Text(
            t.heroTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 32,
              height: 1.05,
              letterSpacing: 1.0,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 4),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  Widget _batmanCamTile(
    AppThemeTokens t,
    String asset,
    String label,
    Color accent, {
    double height = 168,
    Alignment alignment = const Alignment(0, -0.55),
  }) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: t.surfaceHigh,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: alignment,
            cacheWidth: 560,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  t.bg.withValues(alpha: 0.78),
                ],
              ),
            ),
          ),
          Positioned(
            left: 7,
            bottom: 5,
            child: Text(
              label,
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: accent,
                letterSpacing: 0.8,
              )),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SPIDER-MAN — Daily Bugle Asymmetric Comic Panel + Solid Offset Shadows
  // ---------------------------------------------------------------------------
  Widget _buildSpiderManHero(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border, width: 2),
        boxShadow: [
          BoxShadow(color: t.primary, offset: const Offset(4, 4), blurRadius: 0),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left copy & chunky comic buttons
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      color: t.secondary,
                      child: Text(
                        t.heroTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.monoFont(TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: t.bg,
                        )),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'FRIENDLY\nNEIGHBORHOOD',
                        style: t.headingFont(TextStyle(
                          fontSize: 23,
                          height: 1.04,
                          letterSpacing: 0.6,
                          color: t.textPrimary,
                        )),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _nowQueueRow(t),
                    const SizedBox(height: 10),
                    _comicOffsetButton(
                      t: t,
                      label: audio.isPlaying ? 'PAUSAR' : 'REPRODUCIR',
                      bg: t.primary,
                      fg: Colors.white,
                      shadowColor: t.border,
                      icon: audio.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onTap: onPlayToggle,
                    ),
                    const SizedBox(height: 8),
                    _comicOffsetButton(
                      t: t,
                      label: 'MEZCLAR',
                      bg: t.surfaceHigh,
                      fg: t.textPrimary,
                      shadowColor: t.secondary,
                      icon: Icons.shuffle_rounded,
                      iconColor: t.secondary,
                      onTap: onShuffle,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Right tall main comic splash panel (#1)
              Expanded(
                flex: 5,
                child: Container(
                  height: 224,
                  decoration: BoxDecoration(
                    border: Border.all(color: t.border, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: t.secondary,
                        offset: const Offset(4, 4),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.45),
                    cacheWidth: 640,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Bottom twin comic vignette panels (#4 and #9)
          Row(
            children: [
              Expanded(
                child: _comicMiniPanel(
                  t,
                  imgs[1],
                  'PANEL 02',
                  t.primary,
                  alignment: const Alignment(0, -0.50),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _comicMiniPanel(
                  t,
                  imgs[2],
                  'PANEL 03',
                  t.secondary,
                  alignment: const Alignment(0, -0.35),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _comicMiniPanel(
    AppThemeTokens t,
    String asset,
    String label,
    Color shadowColor, {
    Alignment alignment = const Alignment(0, -0.45),
  }) {
    return Container(
      height: 166,
      decoration: BoxDecoration(
        border: Border.all(color: t.border, width: 1.8),
        boxShadow: [
          BoxShadow(color: shadowColor, offset: const Offset(3, 3), blurRadius: 0),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: alignment,
            cacheWidth: 560,
          ),
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              color: t.bg.withValues(alpha: 0.85),
              child: Text(
                label,
                style: t.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                )),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ROGUE X-MEN — 90s Trading Card + Foto 01 / 02 / 03 + Green/Gold Offset
  // ---------------------------------------------------------------------------
  Widget _buildRogueHero(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border, width: 2),
        boxShadow: [
          BoxShadow(color: t.primary, offset: const Offset(4, 4), blurRadius: 0),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Foto 01 Square Trading-Card portrait
              Container(
                width: 118,
                height: 152,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: t.primary, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: t.secondary,
                      offset: const Offset(3, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  imgs[0],
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.55),
                  cacheWidth: 520,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.heroTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.monoFont(TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: t.secondary,
                        letterSpacing: 0.9,
                      )),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.heroTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.headingFont(TextStyle(
                        fontSize: 31,
                        height: 1.02,
                        letterSpacing: 1.1,
                        color: t.textPrimary,
                      )),
                    ),
                    const SizedBox(height: 6),
                    _nowQueueRow(t),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Foto 02 & Foto 03 90s trading-card gallery strip
          Row(
            children: [
              Expanded(
                child: _rogueSlotTile(t, imgs[1], 'FOTO 02', t.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _rogueSlotTile(t, imgs[2], 'FOTO 03', t.secondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: true),
        ],
      ),
    );
  }

  Widget _rogueSlotTile(
    AppThemeTokens t,
    String asset,
    String label,
    Color borderCol,
  ) {
    return Container(
      height: 168,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: borderCol, width: 1.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.60),
            cacheWidth: 560,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  t.bg.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
          Positioned(
            left: 7,
            bottom: 5,
            child: Text(
              label,
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: t.secondary,
              )),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TACTICAL CAM HERO (Rainbow Six Siege: Caveira, Mira, Ela)
  // ---------------------------------------------------------------------------
  Widget _buildTacticalCamHero({
    required String cam1Label,
    required String cam2Label,
    required String cam3Label,
  }) {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 152,
            width: double.infinity,
            decoration: BoxDecoration(
              color: t.surfaceHigh,
              borderRadius: BorderRadius.circular(t.cardRadius),
              border: Border.all(color: t.primary.withValues(alpha: 0.7)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  imgs[0],
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.55),
                  cacheWidth: 900,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        t.bg.withValues(alpha: 0.14),
                        t.bg.withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 10,
                  child: _tagPill(t, cam1Label, t.primary),
                ),
                Positioned(
                  top: 8,
                  right: 10,
                  child: _tagPill(t, 'LIVE', t.secondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _batmanCamTile(t, imgs[1], cam2Label, t.secondary)),
              const SizedBox(width: 8),
              Expanded(child: _batmanCamTile(t, imgs[2], cam3Label, t.primary)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.heroTag,
            style: t.monoFont(TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: t.secondary,
              letterSpacing: 1.2,
            )),
          ),
          const SizedBox(height: 2),
          Text(
            t.heroTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 4),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BLACK CAT — 35mm Noir Filmstrip (0px corners, sprocket holes, hard pink offset)
  // ---------------------------------------------------------------------------
  Widget _buildBlackCatFilmstripHero() {
    final t = tokens;
    final imgs = t.galleryAssets;
    Widget sprockets() => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            9,
            (_) => Container(
              width: 14,
              height: 7,
              decoration: BoxDecoration(
                color: t.bg,
                border: Border.all(color: t.border.withValues(alpha: 0.45)),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border, width: 1.8),
        boxShadow: [
          BoxShadow(color: t.primary, offset: const Offset(4, 4), blurRadius: 0),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sprockets(),
          const SizedBox(height: 8),
          Container(
            height: 224,
            width: double.infinity,
            decoration: BoxDecoration(border: Border.all(color: t.border)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  imgs[0],
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.45),
                  cacheWidth: 900,
                ),
                Positioned(
                  left: 8,
                  bottom: 6,
                  child: _tagPill(t, 'FOTOGRAMA 01 // NOIR', t.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _batmanCamTile(
                  t,
                  imgs[1],
                  'FRAME 02',
                  t.primary,
                  alignment: const Alignment(0, -0.78),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _batmanCamTile(
                  t,
                  imgs[2],
                  'FRAME 03',
                  t.secondary,
                  alignment: const Alignment(0, -0.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          sprockets(),
          const SizedBox(height: 10),
          Text(
            t.heroTag,
            style: t.monoFont(TextStyle(
              fontSize: 10,
              color: t.primary,
              letterSpacing: 1.1,
            )),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              t.heroTitle,
              maxLines: 1,
              style: t.headingFont(TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              )),
            ),
          ),
          const SizedBox(height: 4),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: true),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FLORES MARCHITAS — Asymmetric Petal Herbarium (44 / 12 / 44 / 12)
  // ---------------------------------------------------------------------------
  Widget _buildPetalHerbariumHero() {
    final t = tokens;
    final imgs = t.galleryAssets;
    const petalRadius = BorderRadius.only(
      topLeft: Radius.circular(38),
      topRight: Radius.circular(10),
      bottomRight: Radius.circular(38),
      bottomLeft: Radius.circular(10),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: petalRadius,
                child: Container(
                  width: 132,
                  height: 162,
                  decoration: BoxDecoration(
                    border: Border.all(color: t.primary, width: 1.4),
                    borderRadius: petalRadius,
                  ),
                  child: Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.45),
                    cacheWidth: 600,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HERBARIO N° 04',
                      style: t.monoFont(TextStyle(
                        fontSize: 10,
                        color: t.primary,
                        letterSpacing: 1.0,
                      )),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'PÉTALOS EN\nSILENCIO',
                        style: t.headingFont(TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                          color: t.textPrimary,
                        )),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _nowQueueRow(t),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _roundedMiniSlot(
                  t,
                  imgs[1],
                  114,
                  t.border,
                  alignment: const Alignment(0, -0.55),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _roundedMiniSlot(
                  t,
                  imgs[2],
                  114,
                  t.primary.withValues(alpha: 0.75),
                  alignment: const Alignment(0, -0.50),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // DIAGONAL ENERGY HERO (Goku UI & Nightwing)
  // ---------------------------------------------------------------------------
  Widget _buildDiagonalEnergyHero({
    required String label1,
    required String label2,
    required String label3,
    required bool showGlow,
  }) {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.primary.withValues(alpha: 0.65), width: 1.3),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: t.primary.withValues(alpha: 0.18),
                  blurRadius: 24,
                  spreadRadius: -2,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipPath(
            clipper: _DiagonalSlashClipper(),
            child: Container(
              height: 224,
              width: double.infinity,
              color: t.surfaceHigh,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.60),
                    cacheWidth: 900,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          t.bg.withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _tagPill(t, label1, t.primary),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _batmanCamTile(t, imgs[1], label2, t.primary)),
              const SizedBox(width: 8),
              Expanded(child: _batmanCamTile(t, imgs[2], label3, t.secondary)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.heroTag,
            style: t.monoFont(TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: t.secondary,
              letterSpacing: 1.2,
            )),
          ),
          const SizedBox(height: 2),
          Text(
            t.heroTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 4),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // EDITORIAL GALLERY HERO (Ada Wong Dossier & Catwoman Velvet Diamond)
  // ---------------------------------------------------------------------------
  Widget _buildEditorialGalleryHero({
    required String slot1Tag,
    required String slot2Tag,
    required String slot3Tag,
    required String displayTitle,
    required bool diamondSlot1,
    required Alignment align1,
    required Alignment align2,
    required Alignment align3,
  }) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final portrait = Container(
      width: 136,
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(diamondSlot1 ? 0 : t.cardRadius),
        border: Border.all(
          color: diamondSlot1 ? t.primary : t.secondary.withValues(alpha: 0.75),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        imgs[0],
        fit: BoxFit.cover,
        alignment: align1,
        cacheWidth: 560,
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              diamondSlot1
                  ? ClipPath(clipper: _DiamondBevelClipper(), child: portrait)
                  : portrait,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _tagPill(t, slot1Tag, t.secondary),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        displayTitle,
                        style: t.headingFont(TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.08,
                          color: t.textPrimary,
                        )),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _nowQueueRow(t),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _batmanCamTile(
                  t,
                  imgs[1],
                  slot2Tag,
                  t.primary,
                  height: 170,
                  alignment: align2,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _batmanCamTile(
                  t,
                  imgs[2],
                  slot3Tag,
                  t.secondary,
                  height: 170,
                  alignment: align3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // WONDER WOMAN — Imperial Gold Framed Gallery
  // ---------------------------------------------------------------------------
  Widget _buildImperialGalleryHero() {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.primary.withValues(alpha: 0.75), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            t.heroTag,
            style: t.bodyFont(TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: t.primary,
              letterSpacing: 1.6,
            )),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t.heroTitle,
              maxLines: 1,
              style: t.headingFont(TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              )),
            ),
          ),
          const SizedBox(height: 10),
          _roundedMiniSlot(
            t,
            imgs[0],
            220,
            t.primary,
            alignment: const Alignment(0, -0.78),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _roundedMiniSlot(
                  t,
                  imgs[1],
                  168,
                  t.secondary,
                  alignment: const Alignment(0, -0.55),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _roundedMiniSlot(
                  t,
                  imgs[2],
                  168,
                  t.primary.withValues(alpha: 0.75),
                  alignment: const Alignment(0, -0.75),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FAR CRY SAGA — 3 / 5 / 6 Analog Postcard Montage
  // ---------------------------------------------------------------------------
  Widget _buildPostcardSagaHero() {
    final t = tokens;
    final imgs = t.galleryAssets;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 220,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(t.cardRadius),
              border: Border.all(color: t.primary.withValues(alpha: 0.6)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  imgs[0],
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.60),
                  cacheWidth: 900,
                ),
                Positioned(
                  left: 8,
                  bottom: 6,
                  child: _tagPill(t, 'FC3 // VAAS', t.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _batmanCamTile(t, imgs[1], 'FC5 // HOPE', t.primary)),
              const SizedBox(width: 8),
              Expanded(child: _batmanCamTile(t, imgs[2], 'FC6 // YARA', t.secondary)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.heroTag,
            style: t.monoFont(TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: t.secondary,
              letterSpacing: 1.2,
            )),
          ),
          const SizedBox(height: 2),
          Text(
            t.heroTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 4),
          _nowQueueRow(t),
          const SizedBox(height: 12),
          _actionButtonsRow(t, hardShadow: false),
        ],
      ),
    );
  }

  Widget _roundedMiniSlot(
    AppThemeTokens t,
    String asset,
    double height,
    Color borderCol, {
    Alignment alignment = const Alignment(0, -0.55),
  }) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: borderCol, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: alignment,
        cacheWidth: 560,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Shared compact sub-elements
  // ---------------------------------------------------------------------------
  Widget _tagPill(AppThemeTokens t, String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: t.bg.withValues(alpha: 0.82),
        border: Border.all(color: accent.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: t.monoFont(TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: accent,
          letterSpacing: 0.8,
        )),
      ),
    );
  }

  Widget _nowQueueRow(AppThemeTokens t) {
    return Row(
      children: [
        if (audio.isPlaying) ...[
          MicroEqualizer(
            isPlaying: audio.isPlaying,
            color: t.primary,
            width: 14,
            height: 11,
            barCount: 3,
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            _subtitleText(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
          ),
        ),
      ],
    );
  }

  Widget _comicOffsetButton({
    required AppThemeTokens t,
    required String label,
    required Color bg,
    required Color fg,
    required Color shadowColor,
    required IconData icon,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    return TactileInteractive(
      onTap: onTap,
      pressedScale: 0.95,
      builder: (_, _, _) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: t.border, width: 1.8),
          boxShadow: [
            BoxShadow(color: shadowColor, offset: const Offset(3, 3), blurRadius: 0),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: iconColor ?? fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodyFont(TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: fg,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButtonsRow(AppThemeTokens t, {required bool hardShadow}) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TactileInteractive(
            onTap: onPlayToggle,
            pressedScale: 0.96,
            builder: (_, _, _) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(t.cardRadius),
                border: hardShadow ? Border.all(color: t.border, width: 1.5) : null,
                boxShadow: hardShadow
                    ? [
                        BoxShadow(
                          color: t.secondary,
                          offset: const Offset(3, 3),
                          blurRadius: 0,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedPlayPauseIcon(
                    isPlaying: audio.isPlaying,
                    color: t.bg,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    audio.isPlaying ? 'Pausar' : 'Reproducir',
                    style: t.bodyFont(TextStyle(
                      color: t.bg,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    )),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: TactileInteractive(
            onTap: onShuffle,
            pressedScale: 0.96,
            builder: (_, _, _) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: t.surfaceHigh,
                borderRadius: BorderRadius.circular(t.cardRadius),
                border: Border.all(color: t.border, width: hardShadow ? 1.5 : 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shuffle_rounded, size: 16, color: t.secondary),
                  const SizedBox(width: 5),
                  Text(
                    'Mezclar',
                    style: t.bodyFont(TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    )),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BatVisorClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.84)
      ..lineTo(w * 0.92, h)
      ..lineTo(w * 0.08, h)
      ..lineTo(0, h * 0.84)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DiagonalSlashClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(14, 0)
      ..lineTo(w, 0)
      ..lineTo(w - 14, h)
      ..lineTo(0, h)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DiamondBevelClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(14, 0)
      ..lineTo(w - 14, 0)
      ..lineTo(w, 14)
      ..lineTo(w, h - 14)
      ..lineTo(w - 14, h)
      ..lineTo(14, h)
      ..lineTo(0, h - 14)
      ..lineTo(0, 14)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
