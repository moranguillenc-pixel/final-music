import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeId {
  batman,
  rainbowSix,
  nightwing,
  spiderman,
  blackCat,
  rogue,
  floresMarchitas,
  adaWong,
  catwoman,
  wonderWoman,
  goku,
  farCry5,
  marin,
  zoey,
  nick,
  alya,
  patrickJane,
  haimiya,
  shinHaein,
  akane,
  waguri,
}

enum ThemeArchetype {
  glass,
  swiss,
  tacticalHud,
  comicPanel,
  editorialNoir,
  atmosphericMinimal,
  energyAura,
  analogField,
}

enum ThemeShape {
  rounded,
  chamfer,
  arch,
  blob,
  torn,
  skewed,
  comic,
  filmstrip,
}

enum ThemePlaybackEffect {
  none,
  radarSweep,
  reticlePulse,
  kineticStreak,
  spiderSense,
  xGeneMeter,
  filmReel,
  kiAura,
  jewelGlint,
  imperialGlow,
  petalDrift,
  laserGrid,
  cassetteReel,
  pendulumSwing,
  safeRoomBeacon,
  coffeeSteam,
  sparkleBurst,
  stageBeams,
  snowfall,
  ecgPulse,
  subwayStreak,
  sakuraBloom,
  energyAura,
  softBreath,
}

class ThemeMotion {
  final Duration duration;
  final Curve curve;
  final ThemePlaybackEffect playbackEffect;
  final double pressedScale;

  const ThemeMotion({
    this.duration = const Duration(milliseconds: 200),
    this.curve = Curves.easeOutCubic,
    this.playbackEffect = ThemePlaybackEffect.none,
    this.pressedScale = 0.96,
  });

  static const standard = ThemeMotion();

  static const batmanHud = ThemeMotion(
    duration: Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.radarSweep,
    pressedScale: 0.94,
  );

  static const r6Mechanical = ThemeMotion(
    duration: Duration(milliseconds: 140),
    curve: Curves.easeOutQuart,
    playbackEffect: ThemePlaybackEffect.reticlePulse,
    pressedScale: 0.96,
  );

  static const nightwingKinetic = ThemeMotion(
    duration: Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    playbackEffect: ThemePlaybackEffect.kineticStreak,
    pressedScale: 0.92,
  );

  static const spiderComic = ThemeMotion(
    duration: Duration(milliseconds: 180),
    curve: Curves.easeOutBack,
    playbackEffect: ThemePlaybackEffect.spiderSense,
    pressedScale: 0.92,
  );

  static const rogueCard = ThemeMotion(
    duration: Duration(milliseconds: 190),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.xGeneMeter,
    pressedScale: 0.94,
  );

  static const blackCatFilm = ThemeMotion(
    duration: Duration(milliseconds: 240),
    curve: Curves.easeInOutCubic,
    playbackEffect: ThemePlaybackEffect.filmReel,
    pressedScale: 0.95,
  );

  static const gokuUltra = ThemeMotion(
    duration: Duration(milliseconds: 210),
    curve: Curves.easeOutExpo,
    playbackEffect: ThemePlaybackEffect.kiAura,
    pressedScale: 0.92,
  );

  static const catwomanVelvet = ThemeMotion(
    duration: Duration(milliseconds: 230),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.jewelGlint,
    pressedScale: 0.94,
  );

  static const wonderImperial = ThemeMotion(
    duration: Duration(milliseconds: 250),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.imperialGlow,
    pressedScale: 0.95,
  );

  static const petalDrift = ThemeMotion(
    duration: Duration(milliseconds: 300),
    curve: Curves.easeInOutSine,
    playbackEffect: ThemePlaybackEffect.petalDrift,
    pressedScale: 0.96,
  );

  static const spyLaser = ThemeMotion(
    duration: Duration(milliseconds: 170),
    curve: Curves.easeOutQuart,
    playbackEffect: ThemePlaybackEffect.laserGrid,
    pressedScale: 0.94,
  );

  static const cassetteReel = ThemeMotion(
    duration: Duration(milliseconds: 200),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.cassetteReel,
    pressedScale: 0.94,
  );

  static const pendulumHypnosis = ThemeMotion(
    duration: Duration(milliseconds: 280),
    curve: Curves.easeInOutCubic,
    playbackEffect: ThemePlaybackEffect.pendulumSwing,
    pressedScale: 0.95,
  );

  static const safeRoomFlicker = ThemeMotion(
    duration: Duration(milliseconds: 160),
    curve: Curves.easeOutQuart,
    playbackEffect: ThemePlaybackEffect.safeRoomBeacon,
    pressedScale: 0.93,
  );

  static const coffeeSteam = ThemeMotion(
    duration: Duration(milliseconds: 260),
    curve: Curves.easeInOutCubic,
    playbackEffect: ThemePlaybackEffect.coffeeSteam,
    pressedScale: 0.95,
  );

  static const gyaruSparkle = ThemeMotion(
    duration: Duration(milliseconds: 190),
    curve: Curves.easeOutBack,
    playbackEffect: ThemePlaybackEffect.sparkleBurst,
    pressedScale: 0.92,
  );

  static const stageLaser = ThemeMotion(
    duration: Duration(milliseconds: 170),
    curve: Curves.easeOutExpo,
    playbackEffect: ThemePlaybackEffect.stageBeams,
    pressedScale: 0.92,
  );

  static const snowfall = ThemeMotion(
    duration: Duration(milliseconds: 290),
    curve: Curves.easeInOutSine,
    playbackEffect: ThemePlaybackEffect.snowfall,
    pressedScale: 0.96,
  );

  static const ecgPulse = ThemeMotion(
    duration: Duration(milliseconds: 180),
    curve: Curves.easeOutQuart,
    playbackEffect: ThemePlaybackEffect.ecgPulse,
    pressedScale: 0.94,
  );

  static const trainLights = ThemeMotion(
    duration: Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    playbackEffect: ThemePlaybackEffect.subwayStreak,
    pressedScale: 0.93,
  );

  static const sakuraBloom = ThemeMotion(
    duration: Duration(milliseconds: 300),
    curve: Curves.easeInOutSine,
    playbackEffect: ThemePlaybackEffect.sakuraBloom,
    pressedScale: 0.96,
  );

  static ThemeMotion lerp(ThemeMotion a, ThemeMotion b, double t) {
    final ms = (a.duration.inMilliseconds +
            (b.duration.inMilliseconds - a.duration.inMilliseconds) * t)
        .round();
    return ThemeMotion(
      duration: Duration(milliseconds: ms),
      curve: t < 0.5 ? a.curve : b.curve,
      playbackEffect: t < 0.5 ? a.playbackEffect : b.playbackEffect,
      pressedScale: a.pressedScale + (b.pressedScale - a.pressedScale) * t,
    );
  }
}

class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  final AppThemeId id;
  final ThemeArchetype archetype;
  final String name;
  final String subtitle;
  final String heroTag;
  final String heroTitle;
  final String queueTitle;
  final String? bannerAsset;
  final Color bg;
  final Color surfaceLow;
  final Color surface;
  final Color surfaceHigh;
  final Color primary;
  final Color secondary;
  final Color textPrimary;
  final Color textMuted;
  final Color border;
  final double cardRadius;
  final bool useAmbientBlur;
  final TextStyle Function(TextStyle) bodyFont;
  final TextStyle Function(TextStyle) headingFont;
  final TextStyle Function(TextStyle) monoFont;
  final List<String> galleryAssets;
  final ThemeShape shape;
  final ThemeMotion motion;

  const AppThemeTokens({
    required this.id,
    required this.archetype,
    required this.name,
    required this.subtitle,
    required this.heroTag,
    required this.heroTitle,
    required this.queueTitle,
    required this.bannerAsset,
    required this.bg,
    required this.surfaceLow,
    required this.surface,
    required this.surfaceHigh,
    required this.primary,
    required this.secondary,
    required this.textPrimary,
    required this.textMuted,
    required this.border,
    required this.cardRadius,
    required this.useAmbientBlur,
    required this.bodyFont,
    required this.headingFont,
    required this.monoFont,
    this.galleryAssets = const [],
    this.shape = ThemeShape.rounded,
    this.motion = ThemeMotion.standard,
  });

  static AppThemeTokens of(BuildContext context) =>
      Theme.of(context).extension<AppThemeTokens>()!;

  bool get isStitchTheme => galleryAssets.length >= 3;

  bool get hasStitchHardShadow =>
      id == AppThemeId.spiderman ||
      id == AppThemeId.rogue ||
      id == AppThemeId.blackCat;

  String? get stitchPlayerBadge => switch (id) {
        AppThemeId.batman => 'BATCOMPUTER // CASE #1939',
        AppThemeId.spiderman => 'ISSUE #1962 • SPIDER-SENSE',
        AppThemeId.rogue => 'DANGER ROOM • X-GENE',
        AppThemeId.blackCat => 'REEL 09 // NOIR',
        AppThemeId.floresMarchitas => 'HERBARIO N° 04 • OTOÑO',
        AppThemeId.goku => 'ULTRA INSTINCT // KI',
        AppThemeId.nightwing => 'BLÜDHAVEN // PROTOCOL',
        AppThemeId.rainbowSix => 'TEAM RAINBOW // OPS',
        AppThemeId.adaWong => 'SEPARATE WAYS // DOSSIER',
        AppThemeId.catwoman => 'GOTHAM VELVET // HEIST',
        AppThemeId.wonderWoman => 'THEMYSCIRA // GUERRERA',
        AppThemeId.farCry5 => 'FAR CRY SAGA // 3 · 5 · 6',
        AppThemeId.marin => 'BISQUE DOLL // GYARU',
        AppThemeId.zoey => 'HUNTR/X // SHIN-KAL',
        AppThemeId.nick => 'SAFE ROOM // L4D2',
        AppThemeId.alya => 'ROSHIDERE // СЛАВА',
        AppThemeId.patrickJane => 'CBI // THE MENTALIST',
        AppThemeId.haimiya => 'HAIMIYA-SENPAI // GAP MOE',
        AppThemeId.shinHaein => 'LAST TRAIN // INDIE',
        AppThemeId.akane => 'FAMILIA // CAFÉ TERRACE',
        AppThemeId.waguri => 'KAORU HANA // SAKURA',
      };

  String? get stitchPlaylistTag => switch (id) {
        AppThemeId.batman => 'WAYNE TECH // ARCHIVE',
        AppThemeId.spiderman => 'DAILY BUGLE • ARCHIVO',
        AppThemeId.rogue => 'X-MEN 90s • MUTANT LIST',
        AppThemeId.blackCat => 'NOIR FILMSTRIP // LIST',
        AppThemeId.floresMarchitas => 'DIARIO SONORO • PÉTALOS',
        AppThemeId.goku => 'SCOUTER // PLAYLIST',
        AppThemeId.nightwing => 'BLÜDHAVEN • ARCHIVE',
        AppThemeId.rainbowSix => 'RAINBOW SIX • OPERADORES',
        AppThemeId.adaWong => 'CLASSIFIED // FILE',
        AppThemeId.catwoman => 'MIDNIGHT HEIST • LIST',
        AppThemeId.wonderWoman => 'THEMYSCIRA • ARCHIVE',
        AppThemeId.farCry5 => 'FAR CRY • 3 / 5 / 6',
        AppThemeId.marin => 'COSPLAY STUDIO • LIST',
        AppThemeId.zoey => 'HUNTR/X SETLIST • K-POP',
        AppThemeId.nick => 'GAMBLER // LOADOUT',
        AppThemeId.alya => 'STUDENT COUNCIL • RU',
        AppThemeId.patrickJane => 'RED JOHN // CASE FILES',
        AppThemeId.haimiya => 'INFIRMARY • GYARU LIST',
        AppThemeId.shinHaein => 'LAST TRAIN • TRACKLIST',
        AppThemeId.akane => 'CAFÉ FAMILIA • MENU',
        AppThemeId.waguri => 'PATISSERIE • LIST',
      };

  @override
  AppThemeTokens copyWith({
    Color? primary,
    Color? secondary,
    ThemeShape? shape,
    ThemeMotion? motion,
  }) =>
      AppThemeTokens(
        id: id,
        archetype: archetype,
        name: name,
        subtitle: subtitle,
        heroTag: heroTag,
        heroTitle: heroTitle,
        queueTitle: queueTitle,
        bannerAsset: bannerAsset,
        bg: bg,
        surfaceLow: surfaceLow,
        surface: surface,
        surfaceHigh: surfaceHigh,
        primary: primary ?? this.primary,
        secondary: secondary ?? this.secondary,
        textPrimary: textPrimary,
        textMuted: textMuted,
        border: border,
        cardRadius: cardRadius,
        useAmbientBlur: useAmbientBlur,
        bodyFont: bodyFont,
        headingFont: headingFont,
        monoFont: monoFont,
        galleryAssets: galleryAssets,
        shape: shape ?? this.shape,
        motion: motion ?? this.motion,
      );

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      id: t < 0.5 ? id : other.id,
      archetype: t < 0.5 ? archetype : other.archetype,
      name: t < 0.5 ? name : other.name,
      subtitle: t < 0.5 ? subtitle : other.subtitle,
      heroTag: t < 0.5 ? heroTag : other.heroTag,
      heroTitle: t < 0.5 ? heroTitle : other.heroTitle,
      queueTitle: t < 0.5 ? queueTitle : other.queueTitle,
      bannerAsset: t < 0.5 ? bannerAsset : other.bannerAsset,
      bg: Color.lerp(bg, other.bg, t)!,
      surfaceLow: Color.lerp(surfaceLow, other.surfaceLow, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      cardRadius: t < 0.5 ? cardRadius : other.cardRadius,
      useAmbientBlur: t < 0.5 ? useAmbientBlur : other.useAmbientBlur,
      bodyFont: t < 0.5 ? bodyFont : other.bodyFont,
      headingFont: t < 0.5 ? headingFont : other.headingFont,
      monoFont: t < 0.5 ? monoFont : other.monoFont,
      galleryAssets: t < 0.5 ? galleryAssets : other.galleryAssets,
      shape: t < 0.5 ? shape : other.shape,
      motion: ThemeMotion.lerp(motion, other.motion, t),
    );
  }
}

final Map<AppThemeId, AppThemeTokens> appThemes = {
  AppThemeId.batman: AppThemeTokens(
    id: AppThemeId.batman,
    archetype: ThemeArchetype.tacticalHud,
    name: 'Batman',
    subtitle: 'Batcomputer HUD • Stitch',
    heroTag: 'WAYNE TECH // COMIC',
    heroTitle: 'GOTHAM ARCHIVE',
    queueTitle: 'UP NEXT // QUEUE',
    bannerAsset: 'assets/banners/batman_01.jpg',
    galleryAssets: const [
      'assets/banners/batman_01.jpg',
      'assets/banners/batman_02.jpg',
      'assets/banners/batman_03.jpg',
    ],
    bg: const Color(0xFF0A0D12),
    surfaceLow: const Color(0xFF0E131B),
    surface: const Color(0xFF121720),
    surfaceHigh: const Color(0xFF1B2330),
    primary: const Color(0xFFFACC15),
    secondary: const Color(0xFF06B6D4),
    textPrimary: const Color(0xFFE2E8F0),
    textMuted: const Color(0xFF94A3B8),
    border: const Color(0xFF2D3A4F),
    cardRadius: 4,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.bebasNeue(textStyle: s),
    monoFont: (s) => GoogleFonts.firaCode(textStyle: s),
    shape: ThemeShape.chamfer,
    motion: ThemeMotion.batmanHud,
  ),
  AppThemeId.rainbowSix: AppThemeTokens(
    id: AppThemeId.rainbowSix,
    archetype: ThemeArchetype.tacticalHud,
    name: 'Rainbow Six',
    subtitle: 'Operadoras R6 • Stitch',
    heroTag: 'TEAM RAINBOW // SIEGE',
    heroTitle: 'BREACH PROTOCOL',
    queueTitle: '/// UP NEXT',
    bannerAsset: 'assets/banners/r6_01.jpg',
    galleryAssets: const [
      'assets/banners/r6_01.jpg',
      'assets/banners/r6_02.jpg',
      'assets/banners/r6_03.jpg',
    ],
    bg: const Color(0xFF0D1114),
    surfaceLow: const Color(0xFF11161A),
    surface: const Color(0xFF151B20),
    surfaceHigh: const Color(0xFF1E262E),
    primary: const Color(0xFFF97316),
    secondary: const Color(0xFFEAB308),
    textPrimary: const Color(0xFFF1F5F9),
    textMuted: const Color(0xFF8B9BB0),
    border: const Color(0xFF334155),
    cardRadius: 2,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.rajdhani(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.torn,
    motion: ThemeMotion.r6Mechanical,
  ),
  AppThemeId.nightwing: AppThemeTokens(
    id: AppThemeId.nightwing,
    archetype: ThemeArchetype.tacticalHud,
    name: 'Nightwing',
    subtitle: 'Blüdhaven HUD • Stitch',
    heroTag: 'BLÜDHAVEN // ACROBAT',
    heroTitle: 'NIGHTWING PROTOCOL',
    queueTitle: 'Cola Cinética',
    bannerAsset: 'assets/banners/nightwing_01.jpg',
    galleryAssets: const [
      'assets/banners/nightwing_01.jpg',
      'assets/banners/nightwing_02.jpg',
      'assets/banners/nightwing_03.jpg',
    ],
    bg: const Color(0xFF060D18),
    surfaceLow: const Color(0xFF091220),
    surface: const Color(0xFF0C182B),
    surfaceHigh: const Color(0xFF132540),
    primary: const Color(0xFF0EA5E9),
    secondary: const Color(0xFF7DD3FC),
    textPrimary: const Color(0xFFF0F9FF),
    textMuted: const Color(0xFF93B4D4),
    border: const Color(0xFF1E3A5F),
    cardRadius: 12,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.exo2(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.skewed,
    motion: ThemeMotion.nightwingKinetic,
  ),
  AppThemeId.spiderman: AppThemeTokens(
    id: AppThemeId.spiderman,
    archetype: ThemeArchetype.comicPanel,
    name: 'Spider-Man',
    subtitle: 'Viñetas Cómic • Stitch',
    heroTag: 'DAILY BUGLE // #1969',
    heroTitle: 'FRIENDLY NEIGHBORHOOD',
    queueTitle: 'Próximas Viñetas',
    bannerAsset: 'assets/banners/spiderman_01.jpg',
    galleryAssets: const [
      'assets/banners/spiderman_01.jpg',
      'assets/banners/spiderman_02.jpg',
      'assets/banners/spiderman_03.jpg',
    ],
    bg: const Color(0xFF0B101B),
    surfaceLow: const Color(0xFF0F1626),
    surface: const Color(0xFF131C2E),
    surfaceHigh: const Color(0xFF1B2740),
    primary: const Color(0xFFE11D48),
    secondary: const Color(0xFF3B82F6),
    textPrimary: const Color(0xFFF8FAFC),
    textMuted: const Color(0xFF94A3B8),
    border: const Color(0xFFF8FAFC),
    cardRadius: 2,
    useAmbientBlur: false,
    bodyFont: (s) => GoogleFonts.dmSans(textStyle: s),
    headingFont: (s) => GoogleFonts.anton(textStyle: s),
    monoFont: (s) => GoogleFonts.spaceMono(textStyle: s),
    shape: ThemeShape.comic,
    motion: ThemeMotion.spiderComic,
  ),
  AppThemeId.blackCat: AppThemeTokens(
    id: AppThemeId.blackCat,
    archetype: ThemeArchetype.editorialNoir,
    name: 'Black Cat',
    subtitle: 'Cine Noir 35mm • Stitch',
    heroTag: 'THE THIEF // NOIR FILM',
    heroTitle: 'CURIOSITY & DIAMONDS',
    queueTitle: 'Próximo Golpe',
    bannerAsset: 'assets/banners/black_cat_01.jpg',
    galleryAssets: const [
      'assets/banners/black_cat_01.jpg',
      'assets/banners/black_cat_02.jpg',
      'assets/banners/black_cat_03.jpg',
    ],
    bg: const Color(0xFF0E0B10),
    surfaceLow: const Color(0xFF120E15),
    surface: const Color(0xFF161219),
    surfaceHigh: const Color(0xFF211B26),
    primary: const Color(0xFFEC4899),
    secondary: const Color(0xFFF8FAFC),
    textPrimary: const Color(0xFFF8FAFC),
    textMuted: const Color(0xFFA1A1AA),
    border: const Color(0xFFF8FAFC),
    cardRadius: 0,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.bodoniModa(textStyle: s),
    monoFont: (s) => GoogleFonts.ibmPlexMono(textStyle: s),
    shape: ThemeShape.filmstrip,
    motion: ThemeMotion.blackCatFilm,
  ),
  AppThemeId.rogue: AppThemeTokens(
    id: AppThemeId.rogue,
    archetype: ThemeArchetype.comicPanel,
    name: 'Rogue X-Men',
    subtitle: 'Trading Card 90s • Stitch',
    heroTag: 'X-MEN 90s // SAVAGE LAND',
    heroTitle: 'MUTANT FREQUENCY',
    queueTitle: 'Siguiente Carta',
    bannerAsset: 'assets/banners/rogue_01.jpg',
    galleryAssets: const [
      'assets/banners/rogue_01.jpg',
      'assets/banners/rogue_02.jpg',
      'assets/banners/rogue_03.jpg',
    ],
    bg: const Color(0xFF08140C),
    surfaceLow: const Color(0xFF0C1B11),
    surface: const Color(0xFF0F2215),
    surfaceHigh: const Color(0xFF16301F),
    primary: const Color(0xFF22C55E),
    secondary: const Color(0xFFFACC15),
    textPrimary: const Color(0xFFF0FDF4),
    textMuted: const Color(0xFF9CC4A8),
    border: const Color(0xFFFACC15),
    cardRadius: 6,
    useAmbientBlur: false,
    bodyFont: (s) => GoogleFonts.rubik(textStyle: s),
    headingFont: (s) => GoogleFonts.bangers(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.comic,
    motion: ThemeMotion.rogueCard,
  ),
  AppThemeId.floresMarchitas: AppThemeTokens(
    id: AppThemeId.floresMarchitas,
    archetype: ThemeArchetype.atmosphericMinimal,
    name: 'Flores Marchitas',
    subtitle: 'Herbario Manhwa • Stitch',
    heroTag: 'TEARS ON A WITHERED FLOWER',
    heroTitle: 'PÉTALOS EN SILENCIO',
    queueTitle: 'Siguiente Capítulo',
    bannerAsset: 'assets/banners/flores_marchitas_01.jpg',
    galleryAssets: const [
      'assets/banners/flores_marchitas_01.jpg',
      'assets/banners/flores_marchitas_02.jpg',
      'assets/banners/flores_marchitas_03.jpg',
    ],
    bg: const Color(0xFF130B10),
    surfaceLow: const Color(0xFF180E14),
    surface: const Color(0xFF1E1219),
    surfaceHigh: const Color(0xFF2B1A24),
    primary: const Color(0xFFFB7185),
    secondary: const Color(0xFFFDA4AF),
    textPrimary: const Color(0xFFFCE7F3),
    textMuted: const Color(0xFFC4A3B5),
    border: const Color(0xFF543245),
    cardRadius: 16,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.nunito(textStyle: s),
    headingFont: (s) => GoogleFonts.cormorantGaramond(textStyle: s),
    monoFont: (s) => GoogleFonts.dmMono(textStyle: s),
    shape: ThemeShape.blob,
    motion: ThemeMotion.petalDrift,
  ),
  AppThemeId.adaWong: AppThemeTokens(
    id: AppThemeId.adaWong,
    archetype: ThemeArchetype.editorialNoir,
    name: 'Ada Wong',
    subtitle: 'Dossier Espía RE4 • Stitch',
    heroTag: 'CLASSIFIED // SEPARATE WAYS',
    heroTitle: 'AGENTE EN SOMBRAS',
    queueTitle: 'Objetivo Siguiente',
    bannerAsset: 'assets/banners/ada_wong_01.jpg',
    galleryAssets: const [
      'assets/banners/ada_wong_01.jpg',
      'assets/banners/ada_wong_02.jpg',
      'assets/banners/ada_wong_03.jpg',
    ],
    bg: const Color(0xFF0E090B),
    surfaceLow: const Color(0xFF130C0F),
    surface: const Color(0xFF181013),
    surfaceHigh: const Color(0xFF24171C),
    primary: const Color(0xFFDC2626),
    secondary: const Color(0xFFD4AF37),
    textPrimary: const Color(0xFFF8F1F1),
    textMuted: const Color(0xFFB8A5AA),
    border: const Color(0xFF4A2A32),
    cardRadius: 12,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.manrope(textStyle: s),
    headingFont: (s) => GoogleFonts.playfairDisplay(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.chamfer,
    motion: ThemeMotion.spyLaser,
  ),
  AppThemeId.catwoman: AppThemeTokens(
    id: AppThemeId.catwoman,
    archetype: ThemeArchetype.editorialNoir,
    name: 'Catwoman',
    subtitle: 'Gotham Velvet • Stitch',
    heroTag: 'MIDNIGHT // GOTHAM VELVET',
    heroTitle: 'GOTHAM VELVET',
    queueTitle: 'Siguiente en cola',
    bannerAsset: 'assets/banners/catwoman_01.jpg',
    galleryAssets: const [
      'assets/banners/catwoman_01.jpg',
      'assets/banners/catwoman_02.jpg',
      'assets/banners/catwoman_03.jpg',
    ],
    bg: const Color(0xFF0D0714),
    surfaceLow: const Color(0xFF110A1A),
    surface: const Color(0xFF160D21),
    surfaceHigh: const Color(0xFF221533),
    primary: const Color(0xFFA855F7),
    secondary: const Color(0xFFE9D5FF),
    textPrimary: const Color(0xFFF5F3FF),
    textMuted: const Color(0xFFB4A5CC),
    border: const Color(0xFF4C2E6B),
    cardRadius: 16,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.syne(textStyle: s),
    monoFont: (s) => GoogleFonts.spaceMono(textStyle: s),
    shape: ThemeShape.chamfer,
    motion: ThemeMotion.catwomanVelvet,
  ),
  AppThemeId.wonderWoman: AppThemeTokens(
    id: AppThemeId.wonderWoman,
    archetype: ThemeArchetype.atmosphericMinimal,
    name: 'Wonder Woman',
    subtitle: 'Themyscira Oro • Stitch',
    heroTag: 'THEMYSCIRA // AMAZON',
    heroTitle: 'GUERRERA DE LUZ',
    queueTitle: 'Siguiente',
    bannerAsset: 'assets/banners/wonder_woman_01.jpg',
    galleryAssets: const [
      'assets/banners/wonder_woman_01.jpg',
      'assets/banners/wonder_woman_02.jpg',
      'assets/banners/wonder_woman_03.jpg',
    ],
    bg: const Color(0xFF120912),
    surfaceLow: const Color(0xFF170D17),
    surface: const Color(0xFF1D101D),
    surfaceHigh: const Color(0xFF2A1829),
    primary: const Color(0xFFF5A623),
    secondary: const Color(0xFFC81E3A),
    textPrimary: const Color(0xFFF7EFE5),
    textMuted: const Color(0xFFC4B2BC),
    border: const Color(0xFF5C3D2E),
    cardRadius: 8,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.cinzel(textStyle: s),
    monoFont: (s) => GoogleFonts.cormorantGaramond(textStyle: s),
    shape: ThemeShape.arch,
    motion: ThemeMotion.wonderImperial,
  ),
  AppThemeId.goku: AppThemeTokens(
    id: AppThemeId.goku,
    archetype: ThemeArchetype.energyAura,
    name: 'Goku UI',
    subtitle: 'Scouter Ki • Stitch',
    heroTag: 'DOMINIO DEL INSTINTO',
    heroTitle: 'ULTRA INSTINCT',
    queueTitle: 'Siguiente Batalla',
    bannerAsset: 'assets/banners/goku_ui_01.jpg',
    galleryAssets: const [
      'assets/banners/goku_ui_01.jpg',
      'assets/banners/goku_ui_02.jpg',
      'assets/banners/goku_ui_03.jpg',
    ],
    bg: const Color(0xFF080D1A),
    surfaceLow: const Color(0xFF0B1222),
    surface: const Color(0xFF0F172A),
    surfaceHigh: const Color(0xFF17233D),
    primary: const Color(0xFF38BDF8),
    secondary: const Color(0xFFFF6B1A),
    textPrimary: const Color(0xFFF1F5F9),
    textMuted: const Color(0xFF94A3B8),
    border: const Color(0xFF1E3A5F),
    cardRadius: 12,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.spaceGrotesk(textStyle: s),
    headingFont: (s) => GoogleFonts.chakraPetch(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.skewed,
    motion: ThemeMotion.gokuUltra,
  ),
  AppThemeId.farCry5: AppThemeTokens(
    id: AppThemeId.farCry5,
    archetype: ThemeArchetype.analogField,
    name: 'Far Cry Saga',
    subtitle: 'FC 3 · 5 · 6 • Stitch',
    heroTag: 'ROOK · HOPE · YARA',
    heroTitle: 'FAR CRY RADIO',
    queueTitle: 'A continuación',
    bannerAsset: 'assets/banners/farcry_01.jpg',
    galleryAssets: const [
      'assets/banners/farcry_01.jpg',
      'assets/banners/farcry_02.jpg',
      'assets/banners/farcry_03.jpg',
    ],
    bg: const Color(0xFF0F120E),
    surfaceLow: const Color(0xFF131711),
    surface: const Color(0xFF171C15),
    surfaceHigh: const Color(0xFF22291F),
    primary: const Color(0xFFEAB308),
    secondary: const Color(0xFFEA580C),
    textPrimary: const Color(0xFFF5F2EB),
    textMuted: const Color(0xFFA8A498),
    border: const Color(0xFF3B4435),
    cardRadius: 6,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.workSans(textStyle: s),
    headingFont: (s) => GoogleFonts.oswald(textStyle: s),
    monoFont: (s) => GoogleFonts.ibmPlexMono(textStyle: s),
    shape: ThemeShape.torn,
    motion: ThemeMotion.cassetteReel,
  ),
  AppThemeId.marin: AppThemeTokens(
    id: AppThemeId.marin,
    archetype: ThemeArchetype.comicPanel,
    name: 'Marin Kitagawa',
    subtitle: 'Bisque Doll • Gyaru Pop',
    heroTag: 'COSPLAY STUDIO // 01',
    heroTitle: 'Marin Kitagawa',
    queueTitle: 'ESTUDIO DE COSPLAY',
    bannerAsset: 'assets/banners/marin_01.jpg',
    galleryAssets: const [
      'assets/banners/marin_01.jpg',
      'assets/banners/marin_02.jpg',
      'assets/banners/marin_03.jpg',
    ],
    bg: const Color(0xFF140B14),
    surfaceLow: const Color(0xFF1A0F1A),
    surface: const Color(0xFF221322),
    surfaceHigh: const Color(0xFF301B30),
    primary: const Color(0xFFFF4F9A),
    secondary: const Color(0xFFFFD166),
    textPrimary: const Color(0xFFFFF5FA),
    textMuted: const Color(0xFFD1B3C4),
    border: const Color(0xFF56304E),
    cardRadius: 14,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.spaceGrotesk(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.comic,
    motion: ThemeMotion.gyaruSparkle,
  ),
  AppThemeId.zoey: AppThemeTokens(
    id: AppThemeId.zoey,
    archetype: ThemeArchetype.energyAura,
    name: 'Zoey HUNTR/X',
    subtitle: 'KPop Demon Hunters',
    heroTag: 'HUNTR/X // MAKNAE',
    heroTitle: 'Zoey Stage',
    queueTitle: 'SHIN-KAL SETLIST',
    bannerAsset: 'assets/banners/zoey_01.jpg',
    galleryAssets: const [
      'assets/banners/zoey_01.jpg',
      'assets/banners/zoey_02.jpg',
      'assets/banners/zoey_03.jpg',
    ],
    bg: const Color(0xFF0A1014),
    surfaceLow: const Color(0xFF0E161C),
    surface: const Color(0xFF131E26),
    surfaceHigh: const Color(0xFF1B2B36),
    primary: const Color(0xFF00E5C3),
    secondary: const Color(0xFFA855F7),
    textPrimary: const Color(0xFFF0FDFB),
    textMuted: const Color(0xFF94B4BC),
    border: const Color(0xFF26424E),
    cardRadius: 10,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.chakraPetch(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.skewed,
    motion: ThemeMotion.stageLaser,
  ),
  AppThemeId.nick: AppThemeTokens(
    id: AppThemeId.nick,
    archetype: ThemeArchetype.analogField,
    name: 'Nick L4D2',
    subtitle: 'Safe Room • Gambler',
    heroTag: 'SAFE ROOM // NO MERCY',
    heroTitle: 'Nick • Gambler',
    queueTitle: 'SAFE ROOM QUEUE',
    bannerAsset: 'assets/banners/nick_01.jpg',
    galleryAssets: const [
      'assets/banners/nick_01.jpg',
      'assets/banners/nick_02.jpg',
      'assets/banners/nick_03.jpg',
    ],
    bg: const Color(0xFF0D0E10),
    surfaceLow: const Color(0xFF121417),
    surface: const Color(0xFF181B1F),
    surfaceHigh: const Color(0xFF23282E),
    primary: const Color(0xFFDC2626),
    secondary: const Color(0xFFE5E7EB),
    textPrimary: const Color(0xFFF8FAFC),
    textMuted: const Color(0xFF9CA3AF),
    border: const Color(0xFF374151),
    cardRadius: 4,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.workSans(textStyle: s),
    headingFont: (s) => GoogleFonts.oswald(textStyle: s),
    monoFont: (s) => GoogleFonts.ibmPlexMono(textStyle: s),
    shape: ThemeShape.torn,
    motion: ThemeMotion.safeRoomFlicker,
  ),
  AppThemeId.alya: AppThemeTokens(
    id: AppThemeId.alya,
    archetype: ThemeArchetype.atmosphericMinimal,
    name: 'Alya Kujou',
    subtitle: 'Roshidere • Hielo & Plata',
    heroTag: 'CONSEJO ESTUDIANTIL // RU',
    heroTitle: 'Alya Kujou',
    queueTitle: 'LISTA INVERNAL',
    bannerAsset: 'assets/banners/alya_01.jpg',
    galleryAssets: const [
      'assets/banners/alya_01.jpg',
      'assets/banners/alya_02.jpg',
      'assets/banners/alya_03.jpg',
    ],
    bg: const Color(0xFF0B111C),
    surfaceLow: const Color(0xFF0F1726),
    surface: const Color(0xFF152033),
    surfaceHigh: const Color(0xFF1E2D47),
    primary: const Color(0xFF60A5FA),
    secondary: const Color(0xFFF472B6),
    textPrimary: const Color(0xFFF1F5F9),
    textMuted: const Color(0xFF9FB2CC),
    border: const Color(0xFF2B4063),
    cardRadius: 16,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.playfairDisplay(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.arch,
    motion: ThemeMotion.snowfall,
  ),
  AppThemeId.patrickJane: AppThemeTokens(
    id: AppThemeId.patrickJane,
    archetype: ThemeArchetype.editorialNoir,
    name: 'Patrick Jane',
    subtitle: 'The Mentalist • CBI',
    heroTag: 'CBI CONSULTANT // SACRAMENTO',
    heroTitle: 'Patrick Jane',
    queueTitle: 'EXPEDIENTES CBI',
    bannerAsset: 'assets/banners/patrick_jane_01.jpg',
    galleryAssets: const [
      'assets/banners/patrick_jane_01.jpg',
      'assets/banners/patrick_jane_02.jpg',
      'assets/banners/patrick_jane_03.jpg',
    ],
    bg: const Color(0xFF12100C),
    surfaceLow: const Color(0xFF181510),
    surface: const Color(0xFF201C15),
    surfaceHigh: const Color(0xFF2D271E),
    primary: const Color(0xFFD99B26),
    secondary: const Color(0xFFB91C1C),
    textPrimary: const Color(0xFFFAF6EE),
    textMuted: const Color(0xFFB5A892),
    border: const Color(0xFF473C2D),
    cardRadius: 6,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.cinzel(textStyle: s),
    monoFont: (s) => GoogleFonts.sourceCodePro(textStyle: s),
    shape: ThemeShape.filmstrip,
    motion: ThemeMotion.pendulumHypnosis,
  ),
  AppThemeId.haimiya: AppThemeTokens(
    id: AppThemeId.haimiya,
    archetype: ThemeArchetype.editorialNoir,
    name: 'Mio Haimiya',
    subtitle: 'Haimiya-senpai • Gap Moe',
    heroTag: 'ENFERMERÍA // GYARU',
    heroTitle: 'Mio Haimiya',
    queueTitle: 'ENFERMERÍA SONORA',
    bannerAsset: 'assets/banners/haimiya_01.jpg',
    galleryAssets: const [
      'assets/banners/haimiya_01.jpg',
      'assets/banners/haimiya_02.jpg',
      'assets/banners/haimiya_03.jpg',
    ],
    bg: const Color(0xFF111115),
    surfaceLow: const Color(0xFF16161C),
    surface: const Color(0xFF1D1D25),
    surfaceHigh: const Color(0xFF292934),
    primary: const Color(0xFFFB7185),
    secondary: const Color(0xFFCBD5E1),
    textPrimary: const Color(0xFFF8FAFC),
    textMuted: const Color(0xFFA7ACB8),
    border: const Color(0xFF3E3F4E),
    cardRadius: 8,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.plusJakartaSans(textStyle: s),
    headingFont: (s) => GoogleFonts.syne(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.chamfer,
    motion: ThemeMotion.ecgPulse,
  ),
  AppThemeId.shinHaein: AppThemeTokens(
    id: AppThemeId.shinHaein,
    archetype: ThemeArchetype.energyAura,
    name: 'Shin Hae-In',
    subtitle: 'Last Train • Indie Violet',
    heroTag: 'LAST TRAIN // INDIE ROCK',
    heroTitle: 'Shin Hae-In',
    queueTitle: 'ÚLTIMO TREN',
    bannerAsset: 'assets/banners/shin_haein_01.jpg',
    galleryAssets: const [
      'assets/banners/shin_haein_01.jpg',
      'assets/banners/shin_haein_02.jpg',
      'assets/banners/shin_haein_03.jpg',
    ],
    bg: const Color(0xFF0E0B14),
    surfaceLow: const Color(0xFF14101D),
    surface: const Color(0xFF1B1527),
    surfaceHigh: const Color(0xFF271F38),
    primary: const Color(0xFFA855F7),
    secondary: const Color(0xFFE11D48),
    textPrimary: const Color(0xFFF7F3FF),
    textMuted: const Color(0xFFB3A5C9),
    border: const Color(0xFF3D2E59),
    cardRadius: 10,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.exo2(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.skewed,
    motion: ThemeMotion.trainLights,
  ),
  AppThemeId.akane: AppThemeTokens(
    id: AppThemeId.akane,
    archetype: ThemeArchetype.analogField,
    name: 'Akane Hououji',
    subtitle: 'Café Terrace Familia',
    heroTag: 'CAFÉ FAMILIA // ACOUSTIC',
    heroTitle: 'Akane Hououji',
    queueTitle: 'MENÚ DE LA CAFETERÍA',
    bannerAsset: 'assets/banners/akane_01.jpg',
    galleryAssets: const [
      'assets/banners/akane_01.jpg',
      'assets/banners/akane_02.jpg',
      'assets/banners/akane_03.jpg',
    ],
    bg: const Color(0xFF150E0B),
    surfaceLow: const Color(0xFF1B120F),
    surface: const Color(0xFF241813),
    surfaceHigh: const Color(0xFF32221B),
    primary: const Color(0xFFD97706),
    secondary: const Color(0xFFEF4444),
    textPrimary: const Color(0xFFFDF6EE),
    textMuted: const Color(0xFFC2A898),
    border: const Color(0xFF4D352B),
    cardRadius: 10,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.workSans(textStyle: s),
    headingFont: (s) => GoogleFonts.playfairDisplay(textStyle: s),
    monoFont: (s) => GoogleFonts.ibmPlexMono(textStyle: s),
    shape: ThemeShape.arch,
    motion: ThemeMotion.coffeeSteam,
  ),
  AppThemeId.waguri: AppThemeTokens(
    id: AppThemeId.waguri,
    archetype: ThemeArchetype.atmosphericMinimal,
    name: 'Kaoruko Waguri',
    subtitle: 'Kaoru Hana • Sakura',
    heroTag: 'PATISSERIE // SAKURA',
    heroTitle: 'Kaoruko Waguri',
    queueTitle: 'JARDÍN DE PÉTALOS',
    bannerAsset: 'assets/banners/waguri_01.jpg',
    galleryAssets: const [
      'assets/banners/waguri_01.jpg',
      'assets/banners/waguri_02.jpg',
      'assets/banners/waguri_03.jpg',
    ],
    bg: const Color(0xFF160F14),
    surfaceLow: const Color(0xFF1C141A),
    surface: const Color(0xFF241A21),
    surfaceHigh: const Color(0xFF32242E),
    primary: const Color(0xFFF472B6),
    secondary: const Color(0xFFFEF3C7),
    textPrimary: const Color(0xFFFFF8FB),
    textMuted: const Color(0xFFD3BAC6),
    border: const Color(0xFF523946),
    cardRadius: 20,
    useAmbientBlur: true,
    bodyFont: (s) => GoogleFonts.inter(textStyle: s),
    headingFont: (s) => GoogleFonts.cormorantGaramond(textStyle: s),
    monoFont: (s) => GoogleFonts.jetBrainsMono(textStyle: s),
    shape: ThemeShape.blob,
    motion: ThemeMotion.sakuraBloom,
  ),
};

ThemeData buildMaterialTheme(AppThemeTokens tokens) {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: tokens.bg,
    colorScheme: ColorScheme.dark(
      primary: tokens.primary,
      secondary: tokens.secondary,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
    ),
    dividerColor: tokens.border,
    useMaterial3: true,
    extensions: [tokens],
  );
}

class ThemeController extends ChangeNotifier {
  static const _prefKey = 'selected_theme_id';
  static const _prefNameKey = 'selected_theme_name';
  AppThemeId _current = AppThemeId.batman;

  AppThemeId get current => _current;
  AppThemeTokens get tokens => appThemes[_current]!;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString(_prefNameKey);
    if (savedName != null) {
      final match = AppThemeId.values.where((e) => e.name == savedName);
      if (match.isNotEmpty) {
        _current = match.first;
        notifyListeners();
        return;
      }
    }
    final idx = prefs.getInt(_prefKey) ?? 0;
    final clamped = idx.clamp(0, AppThemeId.values.length - 1);
    _current = AppThemeId.values[clamped];
    notifyListeners();
  }

  Future<void> setTheme(AppThemeId id) async {
    if (_current == id) return;
    _current = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, id.index);
    await prefs.setString(_prefNameKey, id.name);
  }
}
