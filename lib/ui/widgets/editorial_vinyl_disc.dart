import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Circular rotating vinyl disc with subtle grooves, rim contrast halo for dark
/// themes (e.g. Black Cat), and hardware-composited [RotationTransition].
///
/// Battery safe: stops rotation cleanly when [isPlaying] is false or when the
/// app enters background ([AppLifecycleState.paused] / [AppLifecycleState.inactive]).
class EditorialVinylDisc extends StatefulWidget {
  final bool isPlaying;
  final String? thumbnailUrl;
  final String? trackId;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color textMutedColor;
  final bool enableHero;

  const EditorialVinylDisc({
    super.key,
    required this.isPlaying,
    required this.thumbnailUrl,
    required this.trackId,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.textMutedColor,
    this.enableHero = false,
  });

  @override
  State<EditorialVinylDisc> createState() => _EditorialVinylDiscState();
}

class _EditorialVinylDiscState extends State<EditorialVinylDisc>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _rotationController;
  bool _appResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (widget.isPlaying) {
      _rotationController.repeat();
    }
  }

  void _syncRotation() {
    if (widget.isPlaying && _appResumed) {
      if (!_rotationController.isAnimating) {
        _rotationController.repeat();
      }
    } else {
      if (_rotationController.isAnimating) {
        _rotationController.stop();
      }
    }
  }

  @override
  void didUpdateWidget(covariant EditorialVinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncRotation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncRotation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final diameter = math
              .min(constraints.maxWidth, constraints.maxHeight)
              .clamp(140.0, 320.0);
          final labelSize = diameter * 0.50;
          final spindleOuter = diameter * 0.11;
          final spindleInner = diameter * 0.042;

          return Center(
            child: AnimatedScale(
              scale: widget.isPlaying ? 1.0 : 0.96,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              child: Container(
                width: diameter,
                height: diameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // Subtle rim border + faint halo ensures the dark disc stands
                  // out crisply against dark surfaces like Black Cat / Batman.
                  border: Border.all(
                    color: widget.borderColor.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.primaryColor.withValues(alpha: 0.14),
                      blurRadius: 28,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.58),
                      blurRadius: 34,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: RotationTransition(
                  turns: _rotationController,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Vinyl body + concentric grooves + subtle sheen
                      CustomPaint(
                        size: Size.square(diameter),
                        painter: _VinylGroovesPainter(
                          rimColor: widget.borderColor,
                          accentColor: widget.primaryColor,
                        ),
                      ),
                      // Center album art label
                      Container(
                        width: labelSize,
                        height: labelSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.borderColor.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: widget.thumbnailUrl != null &&
                                  widget.thumbnailUrl!.isNotEmpty
                              ? HeroMode(
                                  enabled: widget.enableHero &&
                                      widget.trackId != null,
                                  child: Hero(
                                    tag: 'art_${widget.trackId ?? 'vinyl'}',
                                    child: CachedNetworkImage(
                                      imageUrl: widget.thumbnailUrl!,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => Container(
                                        color: widget.surfaceColor,
                                        child: Icon(
                                          Icons.album_rounded,
                                          size: labelSize * 0.42,
                                          color: widget.textMutedColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : Container(
                                  color: widget.surfaceColor,
                                  child: Icon(
                                    Icons.album_rounded,
                                    size: labelSize * 0.42,
                                    color: widget.primaryColor,
                                  ),
                                ),
                        ),
                      ),
                      // Primary-accented center spindle ring
                      Container(
                        width: spindleOuter,
                        height: spindleOuter,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.primaryColor,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: spindleInner,
                          height: spindleInner,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF0A0A0D),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  final Color rimColor;
  final Color accentColor;

  _VinylGroovesPainter({
    required this.rimColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Deep dark vinyl base with subtle radial depth
    final basePaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFF1A1A22),
          Color(0xFF0E0E13),
          Color(0xFF16161E),
          Color(0xFF0B0B0F),
        ],
        stops: [0.25, 0.55, 0.82, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, basePaint);

    // Subtle diagonal specular sheen across the grooves
    final sheenPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.08),
          Colors.transparent,
          Colors.transparent,
          Colors.white.withValues(alpha: 0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.14, 0.28, 0.50, 0.64, 0.78],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, sheenPaint);

    // Concentric subtle vinyl grooves between label edge and outer rim
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    final innerR = radius * 0.54;
    final outerR = radius * 0.94;
    const grooveCount = 14;
    for (var i = 0; i < grooveCount; i++) {
      final t = i / (grooveCount - 1);
      final r = innerR + (outerR - innerR) * t;
      groovePaint.color = (i % 3 == 0 ? rimColor : Colors.white)
          .withValues(alpha: i % 3 == 0 ? 0.14 : 0.055);
      canvas.drawCircle(center, r, groovePaint);
    }

    // Fine outer inner-edge highlight
    final outerEdgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = accentColor.withValues(alpha: 0.20);
    canvas.drawCircle(center, radius - 1.5, outerEdgePaint);
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) {
    return oldDelegate.rimColor != rimColor ||
        oldDelegate.accentColor != accentColor;
  }
}
