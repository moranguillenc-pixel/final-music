import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

/// Animated diagonal kinetic motion streaks for Nightwing.
/// Isolated in a [RepaintBoundary] and pauses automatically on pause,
/// background, or `MediaQuery.disableAnimationsOf(context)`.
class NightwingKineticStreaks extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;

  const NightwingKineticStreaks({
    super.key,
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  State<NightwingKineticStreaks> createState() => _NightwingKineticStreaksState();
}

class _NightwingKineticStreaksState extends State<NightwingKineticStreaks>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant NightwingKineticStreaks oldWidget) {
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
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _KineticStreaksPainter(
              progress: _ctrl.value,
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

class _KineticStreaksPainter extends CustomPainter {
  final double progress;
  final bool active;
  final Color primary;
  final Color secondary;

  const _KineticStreaksPainter({
    required this.progress,
    required this.active,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Static acrobatic chevron/diagonal accent lines
    final basePaint = Paint()
      ..color = primary.withValues(alpha: active ? 0.34 : 0.16)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(w * 0.65, 0), Offset(w * 0.38, h), basePaint);
    canvas.drawLine(Offset(w * 0.78, 0), Offset(w * 0.51, h), basePaint);

    if (!active) return;

    // Animated diagonal motion streaks sweeping across the canvas
    for (int i = 0; i < 3; i++) {
      final t = (progress + i * 0.33) % 1.0;
      final startX = -w * 0.25 + t * (w * 1.45);
      final y0 = h * (0.18 + i * 0.28);
      final streakLen = w * 0.26;
      final p0 = Offset(startX, y0);
      final p1 = Offset(startX + streakLen, y0 - streakLen * 0.22);

      final streakPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            primary.withValues(alpha: 0.0),
            (i.isEven ? primary : secondary).withValues(alpha: 0.55),
            secondary.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromPoints(p0, p1))
        ..strokeWidth = i == 1 ? 2.6 : 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p0, p1, streakPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _KineticStreaksPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.active != active ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary;
}

class _NightwingDiagonalClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.82)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _NightwingSeamPainter extends CustomPainter {
  final Color primary;
  final Color secondary;

  const _NightwingSeamPainter({required this.primary, required this.secondary});

  @override
  void paint(Canvas canvas, Size size) {
    final p0 = Offset(0, size.height);
    final p1 = Offset(size.width, size.height * 0.82);
    final glow = Paint()
      ..color = primary.withValues(alpha: 0.32)
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p0, p1, glow);
    final core = Paint()
      ..shader = LinearGradient(colors: [primary, secondary])
          .createShader(Rect.fromPoints(p0, p1))
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p0, p1, core);
  }

  @override
  bool shouldRepaint(covariant _NightwingSeamPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}

/// Exclusive Nightwing kinetic & acrobatic Home Hero.
class NightwingKineticHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const NightwingKineticHomeHero({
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
      cut: 14,
      color: t.surface,
      borderColor: t.primary.withValues(alpha: 0.65),
      borderWidth: 1.4,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top kinetic header
          Row(
            children: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(-0.22),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: t.primary,
                  child: Text(
                    audio.isPlaying ? 'KINETIC // LIVE' : 'BLÜDHAVEN',
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: t.bg,
                      letterSpacing: 0.9,
                    )),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'ACROBAT PROTOCOL // 01',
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

          // Diagonal-slashed Hero with animated blue kinetic streaks
          SizedBox(
            height: 210,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipPath(
                  clipper: _NightwingDiagonalClipper(),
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
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              t.bg.withValues(alpha: 0.15),
                              t.bg.withValues(alpha: 0.48),
                              t.bg.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                      NightwingKineticStreaks(
                        isPlaying: audio.isPlaying,
                        primaryColor: t.primary,
                        secondaryColor: t.secondary,
                      ),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _NightwingSeamPainter(
                        primary: t.primary,
                        secondary: t.secondary,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          t.heroTitle,
                          style: t.headingFont(TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            fontStyle: FontStyle.italic,
                            letterSpacing: 1.0,
                            height: 1.05,
                            color: t.textPrimary,
                          )),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track != null
                            ? 'EN RITMO: ${track.title}'
                            : '${audio.allTracks.length} PISTAS EN FLUJO',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyFont(TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: t.secondary,
                        )),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Skewed dual kinetic cards
          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _slantedCard(t, imgs[1], 'NIGHT // 02')),
                const SizedBox(width: 8),
                Expanded(child: _slantedCard(t, imgs[2], 'WING // 03')),
              ],
            ),
          const SizedBox(height: 12),

          // Skewed spring action buttons (>=48dp)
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
                      color: pressed
                          ? t.primary.withValues(alpha: 0.85)
                          : t.primary,
                      shape: const SkewedSlantBorder(slant: 12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(
                          isPlaying: audio.isPlaying,
                          size: 22,
                          color: t.bg,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'IMPULSAR',
                          style: t.headingFont(TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            letterSpacing: 0.8,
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
                    decoration: ShapeDecoration(
                      color: pressed ? t.surfaceHigh : t.surfaceLow,
                      shape: SkewedSlantBorder(
                        slant: 12,
                        side: BorderSide(color: t.secondary, width: 1.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked
                              ? Icons.lock_rounded
                              : Icons.shuffle_rounded,
                          size: 18,
                          color: t.secondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: t.monoFont(TextStyle(
                            fontSize: 11,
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
    );
  }

  Widget _slantedCard(AppThemeTokens t, String asset, String label) {
    return ClipPath(
      clipper: const SkewedCutClipper(slant: 10),
      child: SizedBox(
        height: 86,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.58),
              cacheWidth: 480,
            ),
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
              left: 12,
              right: 12,
              bottom: 5,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: t.secondary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exclusive Nightwing kinetic diagonal-slashed NowPlaying stage.
class NightwingKineticPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const NightwingKineticPlayerStage({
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
      placeholder: (_, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: CircularProgressIndicator(strokeWidth: 2, color: tokens.primary),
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
        Flexible(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipPath(
                clipper: _NightwingDiagonalClipper(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _coverImage(),
                    NightwingKineticStreaks(
                      isPlaying: audio.isPlaying,
                      primaryColor: t.primary,
                      secondaryColor: t.secondary,
                    ),
                    if (audio.isBuffering)
                      Container(
                        color: t.bg.withValues(alpha: 0.52),
                        alignment: Alignment.center,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: t.secondary,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _NightwingSeamPainter(
                      primary: t.primary,
                      secondary: t.secondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(-0.2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                color: t.primary.withValues(alpha: 0.2),
                child: Text(
                  audio.isBuffering ? 'BUFFERING' : 'BLÜDHAVEN // KINETIC',
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: t.secondary,
                  )),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            height: 1.08,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 2),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyFont(TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: t.secondary,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: ShapeDecoration(
              color: Colors.redAccent.withValues(alpha: 0.14),
              shape: SkewedSlantBorder(
                slant: 8,
                side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.85)),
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
                TextButton.icon(
                  onPressed: () {
                    if (audio.currentIndex >= 0) {
                      audio.playAt(audio.currentIndex);
                    }
                  },
                  icon: Icon(Icons.refresh_rounded, size: 16, color: t.secondary),
                  label: Text(
                    'Reintentar',
                    style: t.monoFont(TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: t.secondary,
                    )),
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
