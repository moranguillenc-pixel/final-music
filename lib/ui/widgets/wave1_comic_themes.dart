import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

// =============================================================================
// 1. SPIDER-MAN — Daily Bugle Comic Splash + Animated Spider-Sense Ripples
// =============================================================================

class _SpiderSenseOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;

  const _SpiderSenseOverlay({
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  State<_SpiderSenseOverlay> createState() => _SpiderSenseOverlayState();
}

class _SpiderSenseOverlayState extends State<_SpiderSenseOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _SpiderSenseOverlay oldWidget) {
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
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _SpiderSensePainter(
              t: _ctrl.value,
              active: widget.isPlaying,
              primary: widget.primaryColor,
              secondary: widget.secondaryColor,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _SpiderSensePainter extends CustomPainter {
  final double t;
  final bool active;
  final Color primary;
  final Color secondary;

  const _SpiderSensePainter({
    required this.t,
    required this.active,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Comic halftone dot corner accent (top-left & bottom-right)
    final dotPaint = Paint()..color = secondary.withValues(alpha: 0.22);
    for (int r = 0; r < 4; r++) {
      for (int c = 0; c < 4 - r; c++) {
        canvas.drawCircle(Offset(10.0 + c * 9, 10.0 + r * 9), 2.0, dotPaint);
      }
    }

    if (!active) return;

    // Animated Spider-Sense zigzag electric arcs around upper corners
    final p = Paint()
      ..color = primary.withValues(alpha: (1.0 - t) * 0.85)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final origin = Offset(size.width * 0.5, size.height * 0.12);
    for (int i = 0; i < 6; i++) {
      final angle = -math.pi * 0.85 + i * (math.pi * 0.70 / 5);
      final r0 = 18.0 + t * 28.0;
      final r1 = r0 + 14.0;
      final p0 = Offset(origin.dx + r0 * math.cos(angle), origin.dy + r0 * math.sin(angle));
      final mid = Offset(
        origin.dx + (r0 + 7) * math.cos(angle + 0.08),
        origin.dy + (r0 + 7) * math.sin(angle + 0.08),
      );
      final p1 = Offset(origin.dx + r1 * math.cos(angle), origin.dy + r1 * math.sin(angle));
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(mid.dx, mid.dy)
        ..lineTo(p1.dx, p1.dy);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _SpiderSensePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.active != active;
}

class SpiderManHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const SpiderManHomeHero({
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
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black, width: 2.6),
        boxShadow: [
          BoxShadow(color: t.secondary, offset: const Offset(5, 5), blurRadius: 0),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Daily Bugle comic issue header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: t.primary,
                  border: Border.all(color: Colors.black, width: 1.8),
                ),
                child: Text(
                  'ISSUE #1962',
                  style: GoogleFonts.bangers(
                    fontSize: 13,
                    letterSpacing: 1.2,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    audio.isPlaying ? 'SPIDER-SENSE: TINGLING!' : 'DAILY BUGLE EDITION',
                    style: t.monoFont(TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: t.secondary,
                    )),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Main comic panel + tilted burst badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 215,
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black, width: 2.5),
                  boxShadow: [
                    BoxShadow(color: t.primary, offset: const Offset(4, 4)),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgs.isNotEmpty)
                      Image.asset(
                        imgs[0],
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.58),
                        cacheWidth: 900,
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.5, 1.0],
                          colors: [
                            Colors.transparent,
                            t.bg.withValues(alpha: 0.42),
                            t.bg.withValues(alpha: 0.94),
                          ],
                        ),
                      ),
                    ),
                    _SpiderSenseOverlay(
                      isPlaying: audio.isPlaying,
                      primaryColor: t.primary,
                      secondaryColor: t.secondary,
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              t.heroTitle,
                              style: GoogleFonts.bangers(
                                fontSize: 34,
                                letterSpacing: 1.5,
                                height: 1.0,
                                color: t.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track != null
                                ? 'NOW SPINNING: ${track.title}'
                                : '${audio.allTracks.length} PISTAS EN LA RED',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.monoFont(TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: t.secondary,
                            )),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -10,
                right: -6,
                child: Transform.rotate(
                  angle: 0.14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t.secondary,
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(2, 2))],
                    ),
                    child: Text(
                      audio.isPlaying ? 'THWIP!' : 'POW!',
                      style: GoogleFonts.bangers(
                        fontSize: 15,
                        letterSpacing: 1.2,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dual slanted comic panels
          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _comicMiniPanel(t, imgs[1], 'PANEL 02', -0.02)),
                const SizedBox(width: 10),
                Expanded(child: _comicMiniPanel(t, imgs[2], 'PANEL 03', 0.02)),
              ],
            ),
          const SizedBox(height: 14),

          // Hard-shadowed comic action buttons (>=48dp)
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
                      color: t.primary,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.black, width: 2.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black,
                          offset: pressed ? const Offset(1, 1) : const Offset(4, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSA!' : 'REPRODUCIR!',
                          style: GoogleFonts.bangers(
                            fontSize: 17,
                            letterSpacing: 1.2,
                            color: Colors.white,
                          ),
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
                      color: t.surfaceLow,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.black, width: 2.2),
                      boxShadow: [
                        BoxShadow(
                          color: t.secondary,
                          offset: pressed ? const Offset(1, 1) : const Offset(3, 3),
                        ),
                      ],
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
                          style: GoogleFonts.bangers(
                            fontSize: 15,
                            letterSpacing: 1.0,
                            color: t.textPrimary,
                          ),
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

  Widget _comicMiniPanel(AppThemeTokens t, String asset, String label, double angle) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black, width: 2),
          boxShadow: [BoxShadow(color: t.secondary, offset: const Offset(3, 3))],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.55), cacheWidth: 480),
            Positioned(
              left: 6,
              bottom: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                color: Colors.black.withValues(alpha: 0.8),
                child: Text(
                  label,
                  style: t.monoFont(TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: t.secondary)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpiderManPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const SpiderManPlayerStage({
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
        child: Icon(Icons.music_note_rounded, size: 48, color: tokens.primary),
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
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: _SpiderSenseOverlay(
                  isPlaying: audio.isPlaying,
                  primaryColor: t.primary,
                  secondaryColor: t.secondary,
                ),
              ),
              Transform.rotate(
                angle: -0.035,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.black, width: 3),
                      boxShadow: [
                        BoxShadow(color: t.secondary, offset: const Offset(6, 6)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _coverImage(),
                          if (audio.isBuffering)
                            Container(
                              color: t.bg.withValues(alpha: 0.55),
                              alignment: Alignment.center,
                              child: CircularProgressIndicator(strokeWidth: 2.6, color: t.primary),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -6,
                right: 4,
                child: Transform.rotate(
                  angle: 0.14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t.primary,
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(2, 2))],
                    ),
                    child: Text(
                      audio.isBuffering ? 'LOADING!' : (audio.isPlaying ? 'THWIP!' : 'ISSUE #62'),
                      style: GoogleFonts.bangers(fontSize: 14, letterSpacing: 1.2, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.bangers(
              fontSize: 28,
              letterSpacing: 1.0,
              height: 1.08,
              color: t.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: t.secondary)),
          ),
        ),
        if (audio.lastError != null) _comicErrorRetry(t, audio),
      ],
    );
  }
}

// =============================================================================
// 2. ROGUE X-MEN — 90s Collector Card + Live Animated X-Gene Power Meter
// =============================================================================

class _XGeneAnimatedMeter extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;
  final Color borderColor;

  const _XGeneAnimatedMeter({
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
    required this.borderColor,
  });

  @override
  State<_XGeneAnimatedMeter> createState() => _XGeneAnimatedMeterState();
}

class _XGeneAnimatedMeterState extends State<_XGeneAnimatedMeter>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _XGeneAnimatedMeter oldWidget) {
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
        builder: (_, _) {
          final level = widget.isPlaying ? (0.45 + 0.55 * _ctrl.value) : 0.30;
          final litCount = (level * 8).round().clamp(1, 8);
          return Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(8, (i) {
              final barIdxFromBottom = 7 - i;
              final filled = barIdxFromBottom < litCount;
              return Container(
                height: 8,
                decoration: BoxDecoration(
                  color: filled
                      ? (barIdxFromBottom >= 5 ? widget.primaryColor : widget.secondaryColor)
                      : widget.borderColor.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(1.5),
                  border: Border.all(color: Colors.black, width: 0.8),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class RogueHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const RogueHomeHero({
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.primary, width: 2.6),
        boxShadow: [BoxShadow(color: t.secondary, offset: const Offset(5, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 90s X-Men Trading Card Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: t.primary,
                  border: Border.all(color: Colors.black, width: 1.5),
                ),
                child: Text(
                  'X-MEN 90s // #092',
                  style: t.monoFont(const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  )),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    audio.isPlaying ? 'ABSORPTION: MAX' : 'DANGER ROOM READY',
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: t.secondary,
                    )),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Collector card portrait + live X-Gene vertical power bar
          SizedBox(
            height: 210,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black, width: 2.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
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
                                stops: const [0.0, 0.52, 1.0],
                                colors: [
                                  Colors.transparent,
                                  t.bg.withValues(alpha: 0.35),
                                  t.bg.withValues(alpha: 0.94),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            right: 10,
                            bottom: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    t.heroTitle,
                                    style: GoogleFonts.bangers(
                                      fontSize: 32,
                                      letterSpacing: 1.4,
                                      height: 1.0,
                                      color: t.primary,
                                    ),
                                  ),
                                ),
                                Text(
                                  track != null
                                      ? 'ACTIVA: ${track.title}'
                                      : '${audio.allTracks.length} PISTAS MUTANTES',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.monoFont(TextStyle(
                                    fontSize: 10,
                                    color: t.textPrimary,
                                  )),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                  decoration: BoxDecoration(
                    color: t.surfaceLow,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: t.primary, width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Text('X', style: GoogleFonts.bangers(fontSize: 16, color: t.primary)),
                      Expanded(
                        child: _XGeneAnimatedMeter(
                          isPlaying: audio.isPlaying,
                          primaryColor: t.primary,
                          secondaryColor: t.secondary,
                          borderColor: t.border,
                        ),
                      ),
                      Text(
                        'PWR',
                        style: t.monoFont(TextStyle(fontSize: 7.5, fontWeight: FontWeight.w700, color: t.textMuted)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _collectorMini(t, imgs[1], 'CARD #02')),
                const SizedBox(width: 8),
                Expanded(child: _collectorMini(t, imgs[2], 'CARD #03')),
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
                      color: t.primary,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: t.secondary,
                          offset: pressed ? const Offset(1, 1) : const Offset(4, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: Colors.black),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'REPRODUCIR',
                          style: GoogleFonts.bangers(
                            fontSize: 17,
                            letterSpacing: 1.1,
                            color: Colors.black,
                          ),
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
                      color: t.surfaceLow,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: t.primary, width: 1.8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black,
                          offset: pressed ? const Offset(1, 1) : const Offset(3, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked ? Icons.lock_rounded : Icons.shuffle_rounded,
                          size: 18,
                          color: t.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: GoogleFonts.bangers(
                            fontSize: 15,
                            letterSpacing: 1.0,
                            color: t.textPrimary,
                          ),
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

  Widget _collectorMini(AppThemeTokens t, String asset, String label) {
    return Container(
      height: 84,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: t.primary.withValues(alpha: 0.7), width: 1.6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2.5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.58), cacheWidth: 480),
            Positioned(
              left: 6,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                color: Colors.black.withValues(alpha: 0.8),
                child: Text(label, style: t.monoFont(TextStyle(fontSize: 8.5, color: t.primary))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoguePlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const RoguePlayerStage({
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
        child: Icon(Icons.bolt_rounded, size: 48, color: tokens.primary),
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
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: t.primary, width: 2.5),
              boxShadow: [BoxShadow(color: t.secondary, offset: const Offset(5, 5))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _coverImage(),
                          if (audio.isBuffering)
                            Container(
                              color: t.bg.withValues(alpha: 0.55),
                              alignment: Alignment.center,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: t.primary),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 30,
                  child: Column(
                    children: [
                      Text('X', style: GoogleFonts.bangers(fontSize: 16, color: t.primary)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: _XGeneAnimatedMeter(
                            isPlaying: audio.isPlaying,
                            primaryColor: t.primary,
                            secondaryColor: t.secondary,
                            borderColor: t.border,
                          ),
                        ),
                      ),
                      Text(
                        '90s',
                        style: t.monoFont(TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: t.textMuted)),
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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.bangers(
              fontSize: 27,
              letterSpacing: 1.0,
              height: 1.08,
              color: t.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.displayArtist ?? 'Elige una canción',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t.primary)),
          ),
        ),
        if (audio.lastError != null) _comicErrorRetry(t, audio),
      ],
    );
  }
}

Widget _comicErrorRetry(AppThemeTokens t, AudioController audio) {
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.16),
        border: Border.all(color: Colors.black, width: 1.8),
        boxShadow: const [BoxShadow(color: Colors.redAccent, offset: Offset(3, 3))],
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
            icon: Icon(Icons.refresh_rounded, size: 16, color: t.primary),
            label: Text('Reintentar', style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.primary))),
          ),
        ],
      ),
    ),
  );
}
