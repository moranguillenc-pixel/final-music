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
      duration: const Duration(milliseconds: 4200),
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
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, child) {
          final t = _ctrl.value;
          final pulse = widget.isPlaying
              ? 0.5 + 0.5 * math.sin(t * 2 * math.pi)
              : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Subtle golden sunburst aura behind the arch
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ThemysciraAuraPainter(
                      progress: t,
                      goldColor: widget.goldColor,
                      crimsonColor: widget.accentColor,
                      active: widget.isPlaying,
                    ),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(180),
                    bottom: Radius.circular(14),
                  ),
                  border: Border.all(
                    color: Color.lerp(
                      widget.goldColor,
                      const Color(0xFFFFE58F),
                      pulse * 0.55,
                    )!,
                    width: 2.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.goldColor.withValues(alpha: 0.22 + 0.22 * pulse),
                      blurRadius: 16 + 10 * pulse,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(178),
                    bottom: Radius.circular(12),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child!,
                      // Rising golden Lasso of Truth sparks inside frame
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _LassoSparksPainter(
                              progress: t,
                              goldColor: widget.goldColor,
                              active: widget.isPlaying,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _ThemysciraAuraPainter extends CustomPainter {
  final double progress;
  final Color goldColor;
  final Color crimsonColor;
  final bool active;

  const _ThemysciraAuraPainter({
    required this.progress,
    required this.goldColor,
    required this.crimsonColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.42);
    final maxR = math.max(size.width, size.height) * 0.62;
    final rayCount = 12;
    final rot = active ? progress * math.pi * 2 / rayCount : 0.0;
    final rayAlpha = active ? 0.18 : 0.07;

    for (int i = 0; i < rayCount; i++) {
      final a = rot + i * (2 * math.pi / rayCount);
      final p = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(a - 0.07) * maxR,
          center.dy + math.sin(a - 0.07) * maxR,
        )
        ..lineTo(
          center.dx + math.cos(a + 0.07) * maxR,
          center.dy + math.sin(a + 0.07) * maxR,
        )
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..color = (i.isEven ? goldColor : crimsonColor)
              .withValues(alpha: rayAlpha),
      );
    }

    // Golden Lasso of Truth energy comet orbiting the arch top
    if (active) {
      final arcRect = Rect.fromLTWH(0, 0, size.width, size.height);
      final rrect = RRect.fromRectAndCorners(
        arcRect,
        topLeft: const Radius.circular(180),
        topRight: const Radius.circular(180),
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      );
      final path = Path()..addRRect(rrect);
      final metrics = path.computeMetrics().toList();
      if (metrics.isNotEmpty) {
        final metric = metrics.first;
        final total = metric.length;
        final head = (progress * total) % total;
        final tailLen = total * 0.18;
        final start = (head - tailLen).clamp(0.0, total);
        final seg = metric.extractPath(start, head);
        canvas.drawPath(
          seg,
          Paint()
            ..color = const Color(0xFFFFF0A6).withValues(alpha: 0.92)
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ThemysciraAuraPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class _LassoSparksPainter extends CustomPainter {
  final double progress;
  final Color goldColor;
  final bool active;

  const _LassoSparksPainter({
    required this.progress,
    required this.goldColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseAlpha = active ? 0.65 : 0.2;
    for (int i = 0; i < 10; i++) {
      final seed = (i * 0.371) % 1.0;
      final t = (progress + seed) % 1.0;
      final x = ((i * 0.27 + 0.08) % 0.84 + 0.08) * size.width +
          math.sin(t * 2 * math.pi + i) * 8;
      final y = size.height * (1.0 - t);
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final r = 1.8 + (i % 3) * 0.9;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = goldColor.withValues(alpha: baseAlpha * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LassoSparksPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class _AmazonTiaraCrest extends StatelessWidget {
  final Color goldColor;
  final Color crimsonColor;

  const _AmazonTiaraCrest({
    required this.goldColor,
    required this.crimsonColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 20,
      child: CustomPaint(
        painter: _AmazonTiaraPainter(
          goldColor: goldColor,
          crimsonColor: crimsonColor,
        ),
      ),
    );
  }
}

class _AmazonTiaraPainter extends CustomPainter {
  final Color goldColor;
  final Color crimsonColor;

  const _AmazonTiaraPainter({
    required this.goldColor,
    required this.crimsonColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midX = size.width / 2;
    final tiara = Path()
      ..moveTo(4, size.height - 2)
      ..lineTo(midX - 18, size.height - 6)
      ..lineTo(midX, 2)
      ..lineTo(midX + 18, size.height - 6)
      ..lineTo(size.width - 4, size.height - 2)
      ..lineTo(midX + 14, size.height - 1)
      ..lineTo(midX, 8)
      ..lineTo(midX - 14, size.height - 1)
      ..close();
    canvas.drawPath(tiara, Paint()..color = goldColor);

    // Crimson center star gem
    final star = Path()
      ..moveTo(midX, 7)
      ..lineTo(midX + 3.2, 12.5)
      ..lineTo(midX, 16)
      ..lineTo(midX - 3.2, 12.5)
      ..close();
    canvas.drawPath(star, Paint()..color = crimsonColor);
  }

  @override
  bool shouldRepaint(covariant _AmazonTiaraPainter oldDelegate) =>
      oldDelegate.goldColor != goldColor ||
      oldDelegate.crimsonColor != crimsonColor;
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
        border: Border.all(color: t.primary.withValues(alpha: 0.65), width: 1.4),
      ),
      child: Column(
        children: [
          _AmazonTiaraCrest(goldColor: t.primary, crimsonColor: t.secondary),
          const SizedBox(height: 4),
          Text(
            audio.isPlaying ? '✦  THEMYSCIRA • LASSO ACTIVE  ✦' : '✦  THEMYSCIRA  ✦',
            style: t.monoFont(TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: t.primary,
            )),
          ),
          const SizedBox(height: 10),

          SizedBox(
            height: 215,
            width: double.infinity,
            child: _ImperialArchFrame(
              isPlaying: audio.isPlaying,
              goldColor: t.primary,
              accentColor: t.secondary,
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
        _AmazonTiaraCrest(goldColor: t.primary, crimsonColor: t.secondary),
        const SizedBox(height: 4),
        Text(
          audio.isBuffering ? '✦  CARGANDO  ✦' : '✦  THEMYSCIRA • LASSO OF TRUTH  ✦',
          style: t.monoFont(TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.0,
            color: t.primary,
          )),
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.88,
              child: _ImperialArchFrame(
                isPlaying: audio.isPlaying,
                goldColor: t.primary,
                accentColor: t.secondary,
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
