import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 5. CATWOMAN — Gotham Velvet Heist + Animated Jewel Metallic Glint
// =============================================================================

class _JewelGlintFrame extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;
  final Widget child;

  const _JewelGlintFrame({
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
    required this.child,
  });

  @override
  State<_JewelGlintFrame> createState() => _JewelGlintFrameState();
}

class _JewelGlintFrameState extends State<_JewelGlintFrame>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _JewelGlintFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying &&
        _inForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipPath(
          clipper: const ChamferClipper(cut: 24, allCorners: true),
          child: widget.child,
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => CustomPaint(
                  painter: _JewelGlintPainter(
                    t: _ctrl.value,
                    active: widget.isPlaying,
                    primary: widget.primaryColor,
                    secondary: widget.secondaryColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _JewelGlintPainter extends CustomPainter {
  final double t;
  final bool active;
  final Color primary;
  final Color secondary;

  const _JewelGlintPainter({
    required this.t,
    required this.active,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = const ChamferClipper(cut: 24, allCorners: true).getClip(size);
    final borderPaint = Paint()
      ..color = primary.withValues(alpha: active ? 0.92 : 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(path, borderPaint);

    if (!active) return;

    // Subtle diagonal velvet-gold sheen sweep clipped inside the jewel
    canvas.save();
    canvas.clipPath(path);
    final sweepX = -size.width * 0.4 + t * (size.width * 1.8);
    final sheen = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          secondary.withValues(alpha: 0.24),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(sweepX - 36, 0, 72, size.height));
    canvas.save();
    canvas.rotate(0.25);
    canvas.drawRect(Rect.fromLTWH(sweepX - 36, -size.height * 0.4, 72, size.height * 1.8), sheen);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _JewelGlintPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.active != active;
}

class CatwomanHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const CatwomanHomeHero({
    super.key,
    required this.tokens,
    required this.audio,
    required this.onPlayToggle,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;

    return ThemedShapeContainer(
      tokens: t,
      cut: 16,
      color: t.surface,
      borderColor: t.primary.withValues(alpha: 0.6),
      borderWidth: 1.3,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(width: 8, height: 8, color: t.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    audio.isPlaying ? 'MIDNIGHT HEIST // LIVE' : 'GOTHAM VELVET // VAULT',
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                      color: t.secondary,
                    )),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Jewel-faceted showcase
          SizedBox(
            height: 205,
            width: double.infinity,
            child: _JewelGlintFrame(
              isPlaying: audio.isPlaying,
              primaryColor: t.primary,
              secondaryColor: t.secondary,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imgs.isNotEmpty)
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
                        colors: [Colors.transparent, t.bg.withValues(alpha: 0.92)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            t.heroTitle,
                            style: t.headingFont(TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: t.textPrimary,
                            )),
                          ),
                        ),
                        Text(
                          track != null ? track.title : '${audio.allTracks.length} JOYAS SONORAS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.monoFont(TextStyle(fontSize: 10.5, color: t.secondary)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _velvetGem(t, imgs[1], 'HEIST 02')),
                const SizedBox(width: 8),
                Expanded(child: _velvetGem(t, imgs[2], 'VELVET 03')),
              ],
            ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                flex: 3,
                child: TactileInteractive(
                  onTap: onPlayToggle,
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
                      shape: const DiagonalChamferBorder(cut: 11),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: t.bg),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'REPRODUCIR',
                          style: t.monoFont(TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.bg)),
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
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: pressed ? t.surfaceHigh : t.surfaceLow,
                      shape: DiagonalChamferBorder(
                        cut: 11,
                        side: BorderSide(color: t.secondary, width: 1.2),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked ? Icons.lock_rounded : Icons.shuffle_rounded,
                          size: 18,
                          color: t.secondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.textPrimary)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _velvetGem(AppThemeTokens t, String asset, String label) {
    return ClipPath(
      clipper: const ChamferClipper(cut: 10, allCorners: true),
      child: SizedBox(
        height: 84,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.58), cacheWidth: 480),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, t.bg.withValues(alpha: 0.86)],
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 5,
              child: Text(label, style: t.monoFont(TextStyle(fontSize: 8.5, color: t.secondary))),
            ),
          ],
        ),
      ),
    );
  }
}

class CatwomanPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const CatwomanPlayerStage({
    super.key,
    required this.tokens,
    required this.audio,
    required this.track,
    this.enableHero = false,
  });

  Widget _coverImage() {
    if (track == null || track!.thumbnailUrl.isEmpty) {
      return Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.diamond_outlined, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
    return enableHero ? Hero(tag: 'cover_${track!.videoId}', child: img) : img;
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: _JewelGlintFrame(
                isPlaying: audio.isPlaying,
                primaryColor: t.primary,
                secondaryColor: t.secondary,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _coverImage(),
                    if (audio.isBuffering)
                      Container(
                        color: t.bg.withValues(alpha: 0.55),
                        alignment: Alignment.center,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: t.primary),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.1,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.monoFont(TextStyle(fontSize: 11, letterSpacing: 1.5, color: t.secondary)),
        ),
        if (audio.lastError != null) _royalErrorRetry(t, audio),
      ],
    );
  }
}

// =============================================================================
// 6. WONDER WOMAN — Themyscira Golden Temple Arch + Warm Imperial Halo
// =============================================================================

class _ImperialArchFrame extends StatefulWidget {
  final bool isPlaying;
  final Color goldColor;
  final Color accentColor;
  final Widget child;

  const _ImperialArchFrame({
    required this.isPlaying,
    required this.goldColor,
    required this.accentColor,
    required this.child,
  });

  @override
  State<_ImperialArchFrame> createState() => _ImperialArchFrameState();
}

class _ImperialArchFrameState extends State<_ImperialArchFrame>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _ImperialArchFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying &&
        _inForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, child) {
          final pulse = widget.isPlaying ? _ctrl.value : 0.0;
          return Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(180),
                bottom: Radius.circular(14),
              ),
              border: Border.all(
                color: Color.lerp(widget.goldColor, widget.accentColor, pulse * 0.35)!,
                width: 2.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.goldColor.withValues(alpha: 0.16 + 0.16 * pulse),
                  blurRadius: 16 + 10 * pulse,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(178),
                bottom: Radius.circular(12),
              ),
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class WonderWomanHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const WonderWomanHomeHero({
    super.key,
    required this.tokens,
    required this.audio,
    required this.onPlayToggle,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.vertical(
          top: const Radius.circular(30),
          bottom: Radius.circular(t.cardRadius),
        ),
        border: Border.all(color: t.secondary.withValues(alpha: 0.65), width: 1.4),
      ),
      child: Column(
        children: [
          Text(
            audio.isPlaying ? '✦  THEMYSCIRA • LIVE  ✦' : '✦  THEMYSCIRA  ✦',
            style: t.monoFont(TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: t.secondary,
            )),
          ),
          const SizedBox(height: 10),

          SizedBox(
            height: 215,
            width: double.infinity,
            child: _ImperialArchFrame(
              isPlaying: audio.isPlaying,
              goldColor: t.secondary,
              accentColor: t.primary,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imgs.isNotEmpty)
                    Image.asset(
                      imgs[0],
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.62),
                      cacheWidth: 900,
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, t.bg.withValues(alpha: 0.92)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            t.heroTitle,
                            style: t.headingFont(TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              color: t.textPrimary,
                            )),
                          ),
                        ),
                        Text(
                          track != null ? track.title : '${audio.allTracks.length} HIMNOS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.secondary)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _archTile(t, imgs[1], 'AMAZON II')),
                const SizedBox(width: 8),
                Expanded(child: _archTile(t, imgs[2], 'AEGIS III')),
              ],
            ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                flex: 3,
                child: TactileInteractive(
                  onTap: onPlayToggle,
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: t.secondary, width: 1.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: t.bg),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'REPRODUCIR',
                          style: t.headingFont(TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: t.bg,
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
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pressed ? t.surfaceHigh : t.surfaceLow,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: t.secondary, width: 1.2),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked ? Icons.lock_rounded : Icons.shuffle_rounded,
                          size: 18,
                          color: t.secondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.textPrimary)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _archTile(AppThemeTokens t, String asset, String label) {
    return Container(
      height: 84,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22), bottom: Radius.circular(8)),
        border: Border.all(color: t.secondary.withValues(alpha: 0.65)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(6)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.58), cacheWidth: 480),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, t.bg.withValues(alpha: 0.85)],
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 5,
              child: Text(label, style: t.monoFont(TextStyle(fontSize: 8.5, color: t.secondary))),
            ),
          ],
        ),
      ),
    );
  }
}

class WonderWomanPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const WonderWomanPlayerStage({
    super.key,
    required this.tokens,
    required this.audio,
    required this.track,
    this.enableHero = false,
  });

  Widget _coverImage() {
    if (track == null || track!.thumbnailUrl.isEmpty) {
      return Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.shield_outlined, size: 48, color: tokens.secondary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
    return enableHero ? Hero(tag: 'cover_${track!.videoId}', child: img) : img;
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          audio.isBuffering ? '✦  CARGANDO  ✦' : '✦  THEMYSCIRA  ✦',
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
              child: _ImperialArchFrame(
                isPlaying: audio.isPlaying,
                goldColor: t.secondary,
                accentColor: t.primary,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _coverImage(),
                    if (audio.isBuffering)
                      Container(
                        color: t.bg.withValues(alpha: 0.55),
                        alignment: Alignment.center,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: t.secondary),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            height: 1.1,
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
        if (audio.lastError != null) _royalErrorRetry(t, audio),
      ],
    );
  }
}

Widget _royalErrorRetry(AppThemeTokens t, AudioController audio) {
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              audio.lastError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.monoFont(const TextStyle(fontSize: 10.5, color: Color(0xFFFFB4B4))),
            ),
          ),
          TextButton.icon(
            onPressed: () {
              if (audio.currentIndex >= 0) audio.playAt(audio.currentIndex);
            },
            icon: Icon(Icons.refresh_rounded, size: 16, color: t.secondary),
            label: Text('Reintentar', style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.secondary))),
          ),
        ],
      ),
    ),
  );
}
