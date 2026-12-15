import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 3. ALYA KUJOU — Roshidere Winter Frost + Soft Falling Snowflakes
// =============================================================================

class _SnowfallOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color frostColor;
  final Color blushColor;

  const _SnowfallOverlay({
    required this.isPlaying,
    required this.frostColor,
    required this.blushColor,
  });

  @override
  State<_SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<_SnowfallOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _SnowfallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (!mounted) return;
    final shouldRun = widget.isPlaying &&
        _isForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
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
        builder: (_, _) => CustomPaint(
          painter: _SnowfallPainter(
            progress: _ctrl.value,
            frostColor: widget.frostColor,
            blushColor: widget.blushColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _SnowfallPainter extends CustomPainter {
  final double progress;
  final Color frostColor;
  final Color blushColor;
  final bool active;

  const _SnowfallPainter({
    required this.progress,
    required this.frostColor,
    required this.blushColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseAlpha = active ? 0.72 : 0.30;
    for (int i = 0; i < 16; i++) {
      final seed = (i * 0.6180339) % 1.0;
      final t = (progress + seed) % 1.0;
      final x = ((i * 0.29 + 0.06) % 0.88 + 0.06) * size.width +
          math.sin(t * 2 * math.pi + i) * 12.0;
      final y = t * (size.height + 24) - 12;
      final r = 4.8 + (i % 3) * 2.2;
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final col = (i % 4 == 0 ? blushColor : frostColor)
          .withValues(alpha: baseAlpha * fade);
      final angle = t * math.pi * (i.isEven ? 1.2 : -1.0) + i * 0.5;
      _drawSnowflake(canvas, Offset(x, y), r, angle, col);
    }
  }

  void _drawSnowflake(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = radius > 6.5 ? 1.15 : 0.95
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    for (int arm = 0; arm < 6; arm++) {
      final a = arm * (math.pi / 3);
      final cosA = math.cos(a);
      final sinA = math.sin(a);
      // Main crystal spoke
      canvas.drawLine(
        Offset.zero,
        Offset(cosA * radius, sinA * radius),
        paint,
      );
      // Tiny crystalline V-branches at 62% along the spoke
      final bx = cosA * radius * 0.62;
      final by = sinA * radius * 0.62;
      final branchLen = radius * 0.34;
      for (final side in const [-0.65, 0.65]) {
        final ba = a + side;
        canvas.drawLine(
          Offset(bx, by),
          Offset(bx + math.cos(ba) * branchLen, by + math.sin(ba) * branchLen),
          paint,
        );
      }
    }
    // Bright icy core dot
    canvas.drawCircle(
      Offset.zero,
      radius * 0.16,
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SnowfallPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class AlyaHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const AlyaHomeHero({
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
      decoration: BoxDecoration(
        color: t.surfaceLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.primary.withValues(alpha: 0.55), width: 1.3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            Positioned.fill(
              child: _SnowfallOverlay(
                isPlaying: audio.isPlaying,
                frostColor: t.primary,
                blushColor: t.secondary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: t.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.primary.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          '❄ СОВЕТ // CONSEJO ESTUDIANTIL',
                          style: t.monoFont(TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: t.primary,
                          )),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Winter Arched Window + 2 side snow cards
                  SizedBox(
                    height: 214,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: ClipPath(
                            clipper: const ArchClipper(bottomRadius: 14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  imgs[0],
                                  fit: BoxFit.cover,
                                  alignment: const Alignment(0, -0.78),
                                  cacheWidth: 640,
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        t.bg.withValues(alpha: 0.88),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: 10,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Alya Kujou',
                                        style: t.headingFont(TextStyle(
                                          fontSize: 23,
                                          height: 1.05,
                                          fontWeight: FontWeight.w700,
                                          color: t.textPrimary,
                                        )),
                                      ),
                                      if (track != null)
                                        Text(
                                          track.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.monoFont(TextStyle(
                                            fontSize: 10,
                                            color: t.primary,
                                          )),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              Expanded(
                                child: _FrostMiniTile(
                                  asset: imgs.length > 1 ? imgs[1] : imgs[0],
                                  tag: 'HIELO II',
                                  tokens: t,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: _FrostMiniTile(
                                  asset: imgs.length > 2 ? imgs[2] : imgs[0],
                                  tag: 'PLATA III',
                                  tokens: t,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Controls >= 48dp
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TactileInteractive(
                          onTap: onPlayToggle,
                          pressedScale: t.motion.pressedScale,
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [t.primary, t.secondary],
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  audio.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isPlaying ? 'PAUSAR' : 'REPRODUCIR',
                                  style: t.bodyFont(const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: t.primary.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  audio.isCurrentQueueLocked
                                      ? Icons.lock_rounded
                                      : Icons.shuffle_rounded,
                                  color: t.primary,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                                  style: t.monoFont(TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: t.textPrimary,
                                  )),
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
            ),
          ],
        ),
      ),
    );
  }
}

class _FrostMiniTile extends StatelessWidget {
  final String asset;
  final String tag;
  final AppThemeTokens tokens;

  const _FrostMiniTile({
    required this.asset,
    required this.tag,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.78),
              cacheWidth: 420,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.bg.withValues(alpha: 0.8),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 7,
              bottom: 5,
              child: Text(
                tag,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AlyaPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const AlyaPlayerStage({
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
        child: Icon(Icons.ac_unit_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      placeholder: (_, _) => Container(color: tokens.surface),
      errorWidget: (_, _, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 44, color: tokens.textMuted),
      ),
    );
    if (!enableHero) return img;
    return Hero(tag: 'cover_${track!.videoId}', child: img);
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: _SnowfallOverlay(
              isPlaying: audio.isPlaying,
              frostColor: t.primary,
              blushColor: t.secondary,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 0.94,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: t.surfaceLow,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(140),
                        bottom: Radius.circular(20),
                      ),
                      border: Border.all(
                        color: t.primary.withValues(alpha: 0.7),
                        width: 1.6,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(134),
                        bottom: Radius.circular(14),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _coverImage(),
                          if (audio.isBuffering)
                            Container(
                              color: t.bg.withValues(alpha: 0.55),
                              alignment: Alignment.center,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: t.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '❄ РОШИДЕРЕ // WINTER COUNCIL',
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                letterSpacing: 1.4,
                color: t.secondary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.title ?? 'Sin pista activa',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 23,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.artist ?? 'Alya Kujou',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(
                fontSize: 12.5,
                color: t.textMuted,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _WinterErrorBar(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// 4. MIO HAIMIYA — Infirmary Record + Live ECG Heartbeat Trace
// =============================================================================

class _EcgPulseLine extends StatefulWidget {
  final bool isPlaying;
  final Color pulseColor;
  final double height;

  const _EcgPulseLine({
    required this.isPlaying,
    required this.pulseColor,
    this.height = 28,
  });

  @override
  State<_EcgPulseLine> createState() => _EcgPulseLineState();
}

class _EcgPulseLineState extends State<_EcgPulseLine>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _EcgPulseLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (!mounted) return;
    final shouldRun = widget.isPlaying &&
        _isForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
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
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _EcgPainter(
              phase: _ctrl.value,
              color: widget.pulseColor,
              active: widget.isPlaying,
            ),
          ),
        ),
      ),
    );
  }
}

class _EcgPainter extends CustomPainter {
  final double phase;
  final Color color;
  final bool active;

  const _EcgPainter({
    required this.phase,
    required this.color,
    required this.active,
  });

  double _ecgSample(double u) {
    final x = u % 1.0;
    if (x > 0.36 && x < 0.42) return -0.18;
    if (x >= 0.42 && x < 0.46) return 0.95;
    if (x >= 0.46 && x < 0.50) return -0.55;
    if (x >= 0.50 && x < 0.56) return 0.22;
    return 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final amp = active ? size.height * 0.44 : 1.5;
    final path = Path();
    const steps = 64;
    for (int i = 0; i <= steps; i++) {
      final frac = i / steps;
      final x = frac * size.width;
      final y = midY - _ecgSample(frac * 2.0 - phase) * amp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: active ? 0.9 : 0.35)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _EcgPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.active != active;
}

class HaimiyaHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const HaimiyaHomeHero({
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

    return ClipPath(
      clipper: const ChamferClipper(cut: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.surfaceLow,
          border: Border.all(color: t.primary.withValues(alpha: 0.6), width: 1.4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: t.primary,
                  child: Text(
                    '+ ENFERMERÍA // 01',
                    style: t.monoFont(const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    )),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _EcgPulseLine(
                    isPlaying: audio.isPlaying,
                    pulseColor: t.primary,
                    height: 22,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Infirmary dossier split
            SizedBox(
              height: 210,
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: ClipPath(
                      clipper: const ChamferClipper(cut: 10),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            imgs[0],
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -0.5),
                            cacheWidth: 640,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  t.bg.withValues(alpha: 0.88),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'MIO HAIMIYA',
                                  style: t.headingFont(TextStyle(
                                    fontSize: 21,
                                    height: 1.0,
                                    fontWeight: FontWeight.w800,
                                    color: t.textPrimary,
                                  )),
                                ),
                                if (track != null)
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.monoFont(TextStyle(
                                      fontSize: 10,
                                      color: t.primary,
                                    )),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Column(
                      children: [
                        Expanded(
                          child: _ChartThumb(
                            asset: imgs.length > 1 ? imgs[1] : imgs[0],
                            label: 'GAP MOE 02',
                            tokens: t,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _ChartThumb(
                            asset: imgs.length > 2 ? imgs[2] : imgs[0],
                            label: 'PULSE 03',
                            tokens: t,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Controls >= 48dp
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TactileInteractive(
                    onTap: onPlayToggle,
                    pressedScale: t.motion.pressedScale,
                    builder: (_, _, _) => ClipPath(
                      clipper: const ChamferClipper(cut: 8),
                      child: Container(
                        height: 48,
                        color: t.primary,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              audio.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              audio.isPlaying ? 'PAUSAR' : 'CHECK-UP',
                              style: t.monoFont(const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              )),
                            ),
                          ],
                        ),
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
                    builder: (_, _, _) => Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: t.secondary.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            audio.isCurrentQueueLocked
                                ? Icons.lock_rounded
                                : Icons.shuffle_rounded,
                            color: t.secondary,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                            style: t.monoFont(TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            )),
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
      ),
    );
  }
}

class _ChartThumb extends StatelessWidget {
  final String asset;
  final String label;
  final AppThemeTokens tokens;

  const _ChartThumb({
    required this.asset,
    required this.label,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: tokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.78),
              cacheWidth: 420,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.bg.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 6,
              bottom: 4,
              child: Text(
                label,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HaimiyaPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const HaimiyaPlayerStage({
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
        child: Icon(Icons.monitor_heart_rounded, size: 50, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      placeholder: (_, _) => Container(color: tokens.surface),
      errorWidget: (_, _, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 44, color: tokens.textMuted),
      ),
    );
    if (!enableHero) return img;
    return Hero(tag: 'cover_${track!.videoId}', child: img);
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
              child: ClipPath(
                clipper: const ChamferClipper(cut: 16),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: t.surfaceLow,
                    border: Border.all(
                      color: t.primary.withValues(alpha: 0.75),
                      width: 1.6,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _coverImage(),
                      if (audio.isBuffering)
                        Container(
                          color: t.bg.withValues(alpha: 0.6),
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: t.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _EcgPulseLine(
          isPlaying: audio.isPlaying,
          pulseColor: t.primary,
          height: 24,
        ),
        const SizedBox(height: 6),
        Text(
          track?.title ?? 'Sin registro activo',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 22,
            height: 1.08,
            fontWeight: FontWeight.w800,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.artist ?? 'HAIMIYA-SENPAI // ENFERMERÍA').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(
            fontSize: 10.5,
            color: t.primary,
            letterSpacing: 1.2,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _WinterErrorBar(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

class _WinterErrorBar extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _WinterErrorBar({
    required this.tokens,
    required this.audio,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              audio.lastError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tokens.monoFont(const TextStyle(
                fontSize: 10,
                color: Colors.redAccent,
              )),
            ),
          ),
          if (track != null)
            TextButton(
              onPressed: () {
                if (audio.currentIndex >= 0) {
                  audio.playAt(audio.currentIndex);
                }
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 36),
                foregroundColor: tokens.textPrimary,
              ),
              child: const Text('REINTENTAR'),
            ),
        ],
      ),
    );
  }
}
