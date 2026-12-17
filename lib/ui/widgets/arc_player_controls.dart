import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_themes.dart';

/// Curved tactile progress arc with luminous thumb and live drag-to-seek.
/// Uses exact De Casteljau quadratic Bezier subdivision (no PathMetrics allocs).
class ArcSeekBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final TextStyle timeStyle;
  final ValueChanged<Duration> onSeek;

  const ArcSeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbColor,
    required this.timeStyle,
    required this.onSeek,
  });

  @override
  State<ArcSeekBar> createState() => _ArcSeekBarState();
}

class _ArcSeekBarState extends State<ArcSeekBar> {
  double? _dragProgress;

  double get _liveProgress {
    if (_dragProgress != null) return _dragProgress!;
    final totalMs = widget.duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  double _xToProgress(double dx, double width) {
    const padX = 18.0;
    final usable = (width - padX * 2).clamp(1.0, double.infinity);
    return ((dx - padX) / usable).clamp(0.0, 1.0);
  }

  void _commitSeek(double p) {
    final totalMs = widget.duration.inMilliseconds;
    if (totalMs <= 0) return;
    widget.onSeek(Duration(milliseconds: (totalMs * p).round()));
  }

  String _fmt(Duration d) {
    final total = d.inSeconds;
    if (total < 0) return '0:00';
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = _liveProgress;
    final shownPos = _dragProgress != null && widget.duration.inMilliseconds > 0
        ? Duration(
            milliseconds: (widget.duration.inMilliseconds * p).round(),
          )
        : widget.position;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            final next = _xToProgress(details.localPosition.dx, width);
            HapticFeedback.selectionClick();
            _commitSeek(next);
          },
          onHorizontalDragStart: (details) {
            setState(() {
              _dragProgress = _xToProgress(details.localPosition.dx, width);
            });
          },
          onHorizontalDragUpdate: (details) {
            setState(() {
              _dragProgress = _xToProgress(details.localPosition.dx, width);
            });
          },
          onHorizontalDragEnd: (_) {
            final finalP = _dragProgress;
            setState(() => _dragProgress = null);
            if (finalP != null) {
              HapticFeedback.selectionClick();
              _commitSeek(finalP);
            }
          },
          onHorizontalDragCancel: () {
            setState(() => _dragProgress = null);
          },
          child: SizedBox(
            height: 60,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size(width, 60),
                    painter: _ArcSeekPainter(
                      progress: p,
                      activeColor: widget.activeColor,
                      inactiveColor: widget.inactiveColor,
                      thumbColor: widget.thumbColor,
                      isDragging: _dragProgress != null,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: RichText(
                    text: TextSpan(
                      style: widget.timeStyle,
                      children: [
                        TextSpan(
                          text: _fmt(shownPos),
                          style: widget.timeStyle.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: ' / ${_fmt(widget.duration)}',
                          style: widget.timeStyle.copyWith(
                            color: widget.timeStyle.color?.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ArcSeekPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final bool isDragging;

  const _ArcSeekPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbColor,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 18.0;
    final p0 = Offset(padX, size.height - 10);
    final p1 = Offset(size.width / 2, -6);
    final p2 = Offset(size.width - padX, size.height - 10);

    // 1. Background inactive arc
    final bgPath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);

    final bgPaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(bgPath, bgPaint);

    // 2. Active arc via exact De Casteljau subdivision at t = progress
    final t = progress.clamp(0.0, 1.0);
    final q0 = Offset.lerp(p0, p1, t)!;
    final q1 = Offset.lerp(p1, p2, t)!;
    final bT = Offset.lerp(q0, q1, t)!;

    if (t > 0.002) {
      final activePath = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(q0.dx, q0.dy, bT.dx, bT.dy);

      // Soft glow behind active arc (no MaskFilter blur to save GPU)
      final glowPaint = Paint()
        ..color = activeColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(activePath, glowPaint);

      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(activePath, activePaint);
    }

    // 3. Luminous thumb needle/dot on the arc
    final outerHaloRadius = isDragging ? 13.0 : 9.5;
    canvas.drawCircle(
      bT,
      outerHaloRadius,
      Paint()..color = activeColor.withValues(alpha: isDragging ? 0.32 : 0.22),
    );
    canvas.drawCircle(
      bT,
      isDragging ? 6.5 : 5.2,
      Paint()..color = activeColor,
    );
    canvas.drawCircle(
      bT,
      isDragging ? 6.5 : 5.2,
      Paint()
        ..color = thumbColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcSeekPainter old) {
    return (old.progress - progress).abs() > 0.0008 ||
        old.activeColor != activeColor ||
        old.inactiveColor != inactiveColor ||
        old.thumbColor != thumbColor ||
        old.isDragging != isDragging;
  }
}

/// Aesthetic 3D mechanical keycap button (inspired by custom sculpted keycaps).
/// Guarantees >= 48x48dp touch area and crisp press travel with haptic click.
class MechanicalKeycapButton extends StatefulWidget {
  final AppThemeTokens tokens;
  final IconData icon;
  final double iconSize;
  final Color? iconColor;
  final bool isPrimary;
  final bool isActive;
  final bool isLoading;
  final String? tooltip;
  final VoidCallback onTap;

  const MechanicalKeycapButton({
    super.key,
    required this.tokens,
    required this.icon,
    required this.onTap,
    this.iconSize = 22,
    this.iconColor,
    this.isPrimary = false,
    this.isActive = false,
    this.isLoading = false,
    this.tooltip,
  });

  @override
  State<MechanicalKeycapButton> createState() => _MechanicalKeycapButtonState();
}

class _MechanicalKeycapButtonState extends State<MechanicalKeycapButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final isPrimary = widget.isPrimary;
    final width = isPrimary ? 76.0 : 48.0;
    final height = isPrimary ? 52.0 : 46.0;
    final outerRadius = isPrimary ? 15.0 : 12.0;
    final innerRadius = isPrimary ? 11.0 : 8.5;
    final depth = isPrimary ? 5.0 : 4.0;
    final travel = _pressed ? (depth - 1.5) : 0.0;

    final baseDark = Color.lerp(t.bg, Colors.black, 0.55) ?? const Color(0xFF0A090B);
    final keyHousing = isPrimary
        ? Color.lerp(t.primary, Colors.black, 0.42)!
        : (widget.isActive
            ? Color.lerp(t.primary, t.surface, 0.72)!
            : Color.lerp(t.surface, Colors.black, 0.25)!);

    final lipColor = isPrimary
        ? Color.lerp(t.primary, Colors.black, 0.68)!
        : baseDark;

    final faceTop = isPrimary
        ? Color.lerp(t.primary, Colors.white, 0.16)!
        : (widget.isActive
            ? t.primary.withValues(alpha: 0.24)
            : Color.lerp(t.surface, Colors.white, 0.08)!);

    final faceBottom = isPrimary
        ? Color.lerp(t.primary, Colors.black, 0.22)!
        : Color.lerp(t.surface, Colors.black, 0.18)!;

    final fgColor = widget.iconColor ??
        (isPrimary
            ? (t.primary.computeLuminance() > 0.48
                ? const Color(0xFF0A0A0D)
                : Colors.white)
            : (widget.isActive ? t.primary : t.textPrimary));

    final keycap = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) {
        _setPressed(false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => _setPressed(false),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          child: SizedBox(
            width: width,
            height: height + depth,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                // Keycap 3D bottom wall / switch housing
                Positioned(
                  left: 0,
                  right: 0,
                  top: depth,
                  height: height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: lipColor,
                      borderRadius: BorderRadius.circular(outerRadius),
                      boxShadow: isPrimary
                          ? [
                              BoxShadow(
                                color: t.primary.withValues(alpha: 0.34),
                                blurRadius: 16,
                                spreadRadius: -2,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                    ),
                  ),
                ),
                // Sculpted moving keycap top
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 70),
                  curve: Curves.easeOutCubic,
                  left: 0,
                  right: 0,
                  top: travel,
                  height: height,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: keyHousing,
                      borderRadius: BorderRadius.circular(outerRadius),
                      border: Border.all(
                        color: isPrimary
                            ? Colors.white.withValues(alpha: 0.28)
                            : (widget.isActive
                                ? t.primary.withValues(alpha: 0.55)
                                : Colors.white.withValues(alpha: 0.14)),
                        width: 1,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(innerRadius),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [faceTop, faceBottom],
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(
                              alpha: isPrimary ? 0.36 : 0.16,
                            ),
                            width: 1,
                          ),
                        ),
                      ),
                      child: Center(
                        child: widget.isLoading
                            ? SizedBox(
                                width: math.min(22, widget.iconSize),
                                height: math.min(22, widget.iconSize),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: fgColor,
                                ),
                              )
                            : Icon(
                                widget.icon,
                                size: widget.iconSize,
                                color: fgColor,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: keycap);
    }
    return keycap;
  }
}
