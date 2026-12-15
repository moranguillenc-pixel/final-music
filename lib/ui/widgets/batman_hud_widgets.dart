import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

/// Animated Batcomputer sonar/radar sweep isolated in a [RepaintBoundary].
/// Automatically pauses when [isPlaying] is false, when the app leaves the
/// foreground, or when `MediaQuery.disableAnimationsOf(context)` is true.
class BatmanRadarSweep extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;
  final double size;

  const BatmanRadarSweep({
    super.key,
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
    this.size = 64,
  });

  @override
  State<BatmanRadarSweep> createState() => _BatmanRadarSweepState();
}

class _BatmanRadarSweepState extends State<BatmanRadarSweep>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant BatmanRadarSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tickerEnabled = TickerMode.of(context);
    final shouldRun = widget.isPlaying && _inForeground && tickerEnabled && !reduceMotion;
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
        builder: (_, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _BatmanRadarPainter(
            angle: _ctrl.value * math.pi * 2,
            active: widget.isPlaying,
            primary: widget.primaryColor,
            secondary: widget.secondaryColor,
          ),
        ),
      ),
    );
  }
}

class _BatmanRadarPainter extends CustomPainter {
  final double angle;
  final bool active;
  final Color primary;
  final Color secondary;

  const _BatmanRadarPainter({
    required this.angle,
    required this.active,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 2;

    // Concentric sonar rings
    final ringPaint = Paint()
      ..color = secondary.withValues(alpha: active ? 0.36 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(c, r, ringPaint);
    canvas.drawCircle(c, r * 0.66, ringPaint);
    canvas.drawCircle(c, r * 0.33, ringPaint);

    // Crosshairs
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ringPaint);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ringPaint);

    // Sweep sector when active
    if (active) {
      final sweepRect = Rect.fromCircle(center: c, radius: r);
      final sectorPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 0.55,
          colors: [
            secondary.withValues(alpha: 0.0),
            secondary.withValues(alpha: 0.38),
          ],
          transform: GradientRotation(angle - math.pi * 0.55),
        ).createShader(sweepRect)
        ..style = PaintingStyle.fill;
      canvas.drawArc(sweepRect, angle - math.pi * 0.55, math.pi * 0.55, true, sectorPaint);

      // Leading radar beam
      final tip = Offset(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      canvas.drawLine(
        c,
        tip,
        Paint()
          ..color = primary
          ..strokeWidth = 1.6,
      );

      // Simulated target blip
      final blipAngle = angle - 0.35;
      final blip = Offset(
        c.dx + r * 0.58 * math.cos(blipAngle),
        c.dy + r * 0.58 * math.sin(blipAngle),
      );
      canvas.drawCircle(blip, 2.4, Paint()..color = primary);
    }

    // Center lock dot
    canvas.drawCircle(
      c,
      2.6,
      Paint()..color = active ? primary : secondary.withValues(alpha: 0.4),
    );
  }

  @override
  bool shouldRepaint(covariant _BatmanRadarPainter oldDelegate) =>
      oldDelegate.angle != angle ||
      oldDelegate.active != active ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary;
}

/// Exclusive Batcomputer HUD Hero for HomeTab (Batman theme only).
class BatmanHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const BatmanHomeHero({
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
    final slotIdx = audio.settings.bannerSlotIndex
        .clamp(0, imgs.isEmpty ? 0 : imgs.length - 1);
    final heroAsset = imgs.isNotEmpty ? imgs[slotIdx] : null;
    final heroHeight = (MediaQuery.sizeOf(context).height * 0.56).clamp(360.0, 470.0);

    // True edge-to-edge cinema poster — zero box, fades into scrolled backdrop.
    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (heroAsset != null)
            Image.asset(
              heroAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.58),
              cacheWidth: 960,
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.36, 0.72, 1.0],
                colors: [
                  t.bg.withValues(alpha: 0.25),
                  Colors.transparent,
                  t.bg.withValues(alpha: 0.76),
                  t.bg.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          // Subtle bottom fade into the scrolled translucent backdrop
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 160,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    t.bg.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
          ),
            // Subtle top crimson status badge
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.bg.withValues(alpha: 0.76),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: t.primary.withValues(alpha: 0.65),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: t.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      audio.isPlaying ? 'GOTHAM // LIVE' : t.heroTag,
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: t.secondary,
                      )),
                    ),
                  ],
                ),
              ),
            ),
            // Centered poster title & clean pill buttons
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t.heroTitle,
                      textAlign: TextAlign.center,
                      style: t.headingFont(TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.2,
                        height: 0.96,
                        color: t.secondary,
                        shadows: [
                          Shadow(
                            color: t.primary.withValues(alpha: 0.55),
                            offset: const Offset(0, 3),
                            blurRadius: 14,
                          ),
                        ],
                      )),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    track != null
                        ? track.title
                        : '${audio.allTracks.length} pistas en archivo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: t.bodyFont(TextStyle(
                      fontSize: 12.5,
                      color: t.textMuted,
                    )),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TactileInteractive(
                        onTap: onPlayToggle,
                        pressedScale: t.motion.pressedScale,
                        duration: t.motion.duration,
                        curve: t.motion.curve,
                        builder: (_, pressed, _) => Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          decoration: BoxDecoration(
                            color: pressed
                                ? t.primary.withValues(alpha: 0.85)
                                : t.primary,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: t.primary.withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedPlayPauseIcon(
                                isPlaying: audio.isPlaying,
                                size: 22,
                                color: t.secondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                audio.isPlaying ? 'Pausar' : 'Reproducir',
                                style: t.bodyFont(TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: t.secondary,
                                )),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TactileInteractive(
                        onTap: onShuffle,
                        pressedScale: t.motion.pressedScale,
                        duration: t.motion.duration,
                        curve: t.motion.curve,
                        builder: (_, pressed, _) => Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: (pressed ? t.surfaceHigh : t.bg)
                                .withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: t.secondary.withValues(alpha: 0.55),
                              width: 1.1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                audio.isCurrentQueueLocked
                                    ? Icons.lock_rounded
                                    : Icons.shuffle_rounded,
                                size: 17,
                                color: t.secondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                audio.isCurrentQueueLocked ? 'Fija' : 'Mezclar',
                                style: t.bodyFont(TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: t.secondary,
                                )),
                              ),
                            ],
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
    );
  }
}

/// Exclusive Batcomputer HUD NowPlaying stage (Batman theme only).
/// Includes Hero cover transition, live radar sweep, buffering indicator,
/// and source error card with retry action (>=48dp).
class BatmanPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const BatmanPlayerStage({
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
        child: Icon(Icons.radar_rounded, size: 48, color: tokens.secondary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder: (_, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: CircularProgressIndicator(strokeWidth: 2, color: tokens.secondary),
      ),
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top HUD telemetry bar
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              color: audio.isPlaying ? t.primary : t.secondary,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'BATCOMPUTER // CASE #1939',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.monoFont(TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: t.primary,
                )),
              ),
            ),
            Text(
              audio.isBuffering
                  ? 'BUFFERING...'
                  : (audio.isPlaying ? 'SIGNAL LOCK' : 'STANDBY'),
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: audio.isBuffering ? t.primary : t.secondary,
              )),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Split chamfered cover + live animated Batcomputer Radar HUD
        Flexible(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: ShapeDecoration(
                      color: t.surface,
                      shape: DiagonalChamferBorder(
                        cut: 16,
                        side: BorderSide(color: t.primary, width: 1.8),
                      ),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: ClipPath(
                      clipper: const ChamferClipper(cut: 14),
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
                                color: t.secondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: ThemedShapeContainer(
                  tokens: t,
                  cut: 12,
                  color: t.surface.withValues(alpha: 0.90),
                  borderColor: t.secondary.withValues(alpha: 0.65),
                  borderWidth: 1.2,
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'SONAR HUD',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.monoFont(TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: t.secondary,
                        )),
                      ),
                      Center(
                        child: BatmanRadarSweep(
                          isPlaying: audio.isPlaying,
                          primaryColor: t.primary,
                          secondaryColor: t.secondary,
                          size: 62,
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
                          const SizedBox(height: 2),
                          Text(
                            'NORM: ${audio.normalizeLoudness ? 'ON' : 'OFF'}',
                            style: t.monoFont(TextStyle(
                              fontSize: 8.5,
                              color: t.secondary,
                            )),
                          ),
                          Text(
                            'EQ: ${audio.eqEnabled ? 'ACTIVE' : 'FLAT'}',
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
        const SizedBox(height: 14),

        // Title & Artist (2 lines max, high contrast >= 4.5:1)
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            height: 1.08,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 3),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: t.secondary,
          )),
        ),

        // Explicit Source Error state with Retry button (>=48dp)
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: ShapeDecoration(
              color: Colors.redAccent.withValues(alpha: 0.14),
              shape: DiagonalChamferBorder(
                cut: 8,
                side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.8)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    audio.lastError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFFFFB4B4),
                    )),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: t.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () {
                      if (audio.currentIndex >= 0) {
                        audio.playAt(audio.currentIndex);
                      }
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(
                      'Reintentar',
                      style: t.monoFont(TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: t.primary,
                      )),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
