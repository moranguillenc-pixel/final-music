import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 1. FLORES MARCHITAS — Herbario Manhwa + Drifting Rose Petals
// =============================================================================

class _PetalDriftOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color petalColor;
  final Color accentColor;
  final int petalCount;

  const _PetalDriftOverlay({
    required this.isPlaying,
    required this.petalColor,
    required this.accentColor,
    this.petalCount = 14,
  });

  @override
  State<_PetalDriftOverlay> createState() => _PetalDriftOverlayState();
}

class _PetalDriftOverlayState extends State<_PetalDriftOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _PetalDriftOverlay oldWidget) {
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
        builder: (_, __) => CustomPaint(
          painter: _PetalDriftPainter(
            progress: _ctrl.value,
            petalColor: widget.petalColor,
            accentColor: widget.accentColor,
            petalCount: widget.petalCount,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _PetalDriftPainter extends CustomPainter {
  final double progress;
  final Color petalColor;
  final Color accentColor;
  final int petalCount;
  final bool active;

  const _PetalDriftPainter({
    required this.progress,
    required this.petalColor,
    required this.accentColor,
    required this.petalCount,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseAlpha = active ? 0.42 : 0.16;
    for (int i = 0; i < petalCount; i++) {
      final seed = (i * 1.6180339) % 1.0;
      final t = (progress + seed) % 1.0;
      final xBase = ((i * 0.37 + 0.08) % 0.86 + 0.07) * size.width;
      final sway = math.sin((t * 2 * math.pi) + i * 1.4) * 18.0;
      final x = xBase + sway;
      final y = t * (size.height + 24) - 12;
      final fade = (math.sin(t * math.pi)).clamp(0.0, 1.0);
      final angle = t * math.pi * 1.8 + i;
      final rx = 4.0 + (i % 3) * 1.5;
      final ry = rx * 1.65;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final paint = Paint()
        ..color = (i.isEven ? petalColor : accentColor)
            .withValues(alpha: baseAlpha * fade)
        ..style = PaintingStyle.fill;
      final path = Path()
        ..moveTo(0, -ry)
        ..quadraticBezierTo(rx * 1.2, 0, 0, ry)
        ..quadraticBezierTo(-rx * 1.2, 0, 0, -ry)
        ..close();
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PetalDriftPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class FloresMarchitasHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const FloresMarchitasHomeHero({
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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.border.withValues(alpha: 0.7), width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            Positioned.fill(
              child: _PetalDriftOverlay(
                isPlaying: audio.isPlaying,
                petalColor: t.primary,
                accentColor: t.secondary,
                petalCount: 16,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Herbarium header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: t.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.primary.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          'HERBARIO // CAP. 01',
                          style: t.monoFont(TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: t.secondary,
                          )),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        audio.isPlaying ? '✿ EN FLOR' : '✿ EN PAUSA',
                        style: t.monoFont(TextStyle(
                          fontSize: 9.5,
                          color: t.textMuted,
                          letterSpacing: 1.0,
                        )),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Organic arch + side pressed cards
                  SizedBox(
                    height: 224,
                    child: Row(
                      children: [
                        // Main organic blob/arch frame
                        Expanded(
                          flex: 6,
                          child: ClipPath(
                            clipper: const BlobClipper(),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  imgs[0],
                                  fit: BoxFit.cover,
                                  alignment: const Alignment(0, -0.45),
                                  cacheWidth: 640,
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        t.bg.withValues(alpha: 0.25),
                                        t.bg.withValues(alpha: 0.88),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: 12,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'PÉTALOS EN SILENCIO',
                                        maxLines: 2,
                                        style: t.headingFont(TextStyle(
                                          fontSize: 22,
                                          height: 1.05,
                                          fontStyle: FontStyle.italic,
                                          fontWeight: FontWeight.w700,
                                          color: t.textPrimary,
                                        )),
                                      ),
                                      if (track != null) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          track.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.bodyFont(TextStyle(
                                            fontSize: 11.5,
                                            color: t.secondary,
                                          )),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Two pressed specimen cards stacked
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              Expanded(
                                child: _SpecimenMiniCard(
                                  asset: imgs.length > 1 ? imgs[1] : imgs[0],
                                  label: 'LÁGRIMA II',
                                  tokens: t,
                                  alignment: const Alignment(0, -0.55),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: _SpecimenMiniCard(
                                  asset: imgs.length > 2 ? imgs[2] : imgs[0],
                                  label: 'ESPINAS III',
                                  tokens: t,
                                  alignment: const Alignment(0, -0.45),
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
                          builder: (_, __, ___) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [t.primary, const Color(0xFFE11D48)],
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
                                  audio.isPlaying ? 'PAUSAR' : 'ESCUCHAR',
                                  style: t.bodyFont(const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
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
                          builder: (_, __, ___) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: t.primary.withValues(alpha: 0.45),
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
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecimenMiniCard extends StatelessWidget {
  final String asset;
  final String label;
  final AppThemeTokens tokens;
  final Alignment alignment;

  const _SpecimenMiniCard({
    required this.asset,
    required this.label,
    required this.tokens,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border.withValues(alpha: 0.7)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: alignment,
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
              left: 8,
              bottom: 6,
              child: Text(
                label,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: tokens.secondary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FloresMarchitasPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const FloresMarchitasPlayerStage({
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
        child: Icon(Icons.local_florist_rounded,
            size: 50, color: tokens.secondary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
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

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: _PetalDriftOverlay(
              isPlaying: audio.isPlaying,
              petalColor: t.primary,
              accentColor: t.secondary,
              petalCount: 18,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 0.92,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: t.surfaceLow,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(140),
                        bottom: Radius.circular(24),
                      ),
                      border: Border.all(
                        color: t.primary.withValues(alpha: 0.6),
                        width: 1.4,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(134),
                        bottom: Radius.circular(18),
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
                                color: t.secondary,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 28, height: 1, color: t.primary.withValues(alpha: 0.5)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'TEARS ON A WITHERED FLOWER',
                    style: t.monoFont(TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.5,
                      color: t.secondary,
                    )),
                  ),
                ),
                Container(width: 28, height: 1, color: t.primary.withValues(alpha: 0.5)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              track?.title ?? 'Sin pista activa',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 26,
                height: 1.08,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.artist ?? 'Selecciona una canción',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.bodyFont(TextStyle(
                fontSize: 13,
                color: t.textMuted,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _ErrorRetryChip(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// 2. ADA WONG — Classified RE4 Spy Dossier + Crimson Laser Sweep
// =============================================================================

class _LaserSweepOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color laserColor;
  final Color goldColor;

  const _LaserSweepOverlay({
    required this.isPlaying,
    required this.laserColor,
    required this.goldColor,
  });

  @override
  State<_LaserSweepOverlay> createState() => _LaserSweepOverlayState();
}

class _LaserSweepOverlayState extends State<_LaserSweepOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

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
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _LaserSweepOverlay oldWidget) {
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
      if (!_ctrl.isAnimating) _ctrl.repeat(reverse: true);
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
        builder: (_, __) => CustomPaint(
          painter: _LaserSweepPainter(
            progress: _ctrl.value,
            laserColor: widget.laserColor,
            goldColor: widget.goldColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _LaserSweepPainter extends CustomPainter {
  final double progress;
  final Color laserColor;
  final Color goldColor;
  final bool active;

  const _LaserSweepPainter({
    required this.progress,
    required this.laserColor,
    required this.goldColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle gold biometric corner ticks
    final cornerPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.55)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    const len = 14.0;
    canvas.drawPath(
      Path()
        ..moveTo(8, 8 + len)
        ..lineTo(8, 8)
        ..lineTo(8 + len, 8)
        ..moveTo(size.width - 8 - len, 8)
        ..lineTo(size.width - 8, 8)
        ..lineTo(size.width - 8, 8 + len)
        ..moveTo(8, size.height - 8 - len)
        ..lineTo(8, size.height - 8)
        ..lineTo(8 + len, size.height - 8)
        ..moveTo(size.width - 8 - len, size.height - 8)
        ..lineTo(size.width - 8, size.height - 8)
        ..lineTo(size.width - 8, size.height - 8 - len),
      cornerPaint,
    );

    if (!active) return;

    final y = 14 + progress * (size.height - 28);
    // Soft crimson glow band
    final glowRect = Rect.fromLTWH(0, y - 16, size.width, 32);
    final glowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          laserColor.withValues(alpha: 0.0),
          laserColor.withValues(alpha: 0.28),
          laserColor.withValues(alpha: 0.0),
        ],
      ).createShader(glowRect);
    canvas.drawRect(glowRect, glowPaint);

    // Sharp laser beam
    final linePaint = Paint()
      ..color = laserColor.withValues(alpha: 0.85)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(6, y), Offset(size.width - 6, y), linePaint);
  }

  @override
  bool shouldRepaint(covariant _LaserSweepPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class AdaWongHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const AdaWongHomeHero({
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
          border: Border.all(color: t.primary.withValues(alpha: 0.55), width: 1.4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Classified Stamp
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    'TOP SECRET // RE4',
                    style: t.monoFont(const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    )),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SEPARATE WAYS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 1.3,
                      color: t.secondary,
                    )),
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: audio.isPlaying ? t.primary : t.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Main dossier photo with live laser sweep
            SizedBox(
              height: 176,
              child: ClipPath(
                clipper: const ChamferClipper(cut: 10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      imgs[0],
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.55),
                      cacheWidth: 640,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            t.bg.withValues(alpha: 0.88),
                            t.bg.withValues(alpha: 0.25),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: _LaserSweepOverlay(
                        isPlaying: audio.isPlaying,
                        laserColor: t.primary,
                        goldColor: t.secondary,
                      ),
                    ),
                    Positioned(
                      left: 14,
                      bottom: 14,
                      right: 90,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DOSSIER #04',
                            style: t.monoFont(TextStyle(
                              fontSize: 9.5,
                              color: t.secondary,
                              letterSpacing: 1.5,
                            )),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'AGENTE EN\nSOMBRAS',
                            maxLines: 2,
                            style: t.headingFont(TextStyle(
                              fontSize: 24,
                              height: 1.02,
                              fontWeight: FontWeight.w800,
                              color: t.textPrimary,
                            )),
                          ),
                          if (track != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.monoFont(TextStyle(
                                fontSize: 10.5,
                                color: t.textMuted,
                              )),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Evidence strip (2 pinned files)
            SizedBox(
              height: 110,
              child: Row(
                children: [
                  Expanded(
                    child: _EvidenceThumb(
                      asset: imgs.length > 1 ? imgs[1] : imgs[0],
                      tag: 'EVIDENCE 02',
                      tokens: t,
                      alignment: const Alignment(0, -0.8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _EvidenceThumb(
                      asset: imgs.length > 2 ? imgs[2] : imgs[0],
                      tag: 'FILE 03',
                      tokens: t,
                      alignment: const Alignment(0, -0.55),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Action buttons >= 48dp
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TactileInteractive(
                    onTap: onPlayToggle,
                    pressedScale: t.motion.pressedScale,
                    builder: (_, __, ___) => ClipPath(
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
                              audio.isPlaying ? 'PAUSAR MISIÓN' : 'INICIAR',
                              style: t.monoFont(const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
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
                    builder: (_, __, ___) => ClipPath(
                      clipper: const ChamferClipper(cut: 8),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: t.surface,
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
                              audio.isCurrentQueueLocked ? 'FIJA' : 'SHUFFLE',
                              style: t.monoFont(TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: t.secondary,
                              )),
                            ),
                          ],
                        ),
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

class _EvidenceThumb extends StatelessWidget {
  final String asset;
  final String tag;
  final AppThemeTokens tokens;
  final Alignment alignment;

  const _EvidenceThumb({
    required this.asset,
    required this.tag,
    required this.tokens,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: tokens.border, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: alignment,
              cacheWidth: 420,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.bg.withValues(alpha: 0.84),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 5,
              child: Text(
                tag,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.secondary,
                  letterSpacing: 1.0,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdaWongPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const AdaWongPlayerStage({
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
        child: Icon(Icons.fingerprint_rounded, size: 52, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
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

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Classified telemetry strip
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              color: t.primary,
              child: Text(
                'CLASSIFIED',
                style: t.monoFont(const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 1.2,
                )),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'SUBJECT // CLEARANCE LV.4',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  color: t.secondary,
                  letterSpacing: 1.1,
                )),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipPath(
                clipper: const ChamferClipper(cut: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: t.surfaceLow,
                    border: Border.all(
                      color: t.secondary.withValues(alpha: 0.75),
                      width: 1.6,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _coverImage(),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _LaserSweepOverlay(
                            isPlaying: audio.isPlaying,
                            laserColor: t.primary,
                            goldColor: t.secondary,
                          ),
                        ),
                      ),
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
        const SizedBox(height: 14),
        Text(
          track?.title ?? 'Sin objetivo activo',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.artist ?? 'SEPARATE WAYS').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            letterSpacing: 1.3,
            color: t.secondary,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _ErrorRetryChip(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

class _ErrorRetryChip extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _ErrorRetryChip({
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
