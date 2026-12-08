import 'dart:math';

import 'package:flutter/material.dart';

/// Lightweight deterministic waveform progress bar with a 48px minimum touch
/// target (`HitTestBehavior.opaque`) and clear drag thumb for 60 FPS Android UX.
class WaveformSeekBar extends StatefulWidget {
  final String trackId;
  final Duration position;
  final Duration duration;
  final Color activeColor;
  final Color inactiveColor;
  final ValueChanged<Duration> onSeek;

  const WaveformSeekBar({
    super.key,
    required this.trackId,
    required this.position,
    required this.duration,
    required this.activeColor,
    required this.inactiveColor,
    required this.onSeek,
  });

  @override
  State<WaveformSeekBar> createState() => _WaveformSeekBarState();
}

class _WaveformSeekBarState extends State<WaveformSeekBar> {
  static const int _barCount = 44;

  double? _dragFraction;
  String _cachedTrackId = '';
  List<double> _heights = const [];

  @override
  void initState() {
    super.initState();
    _ensureWaveform(widget.trackId);
  }

  @override
  void didUpdateWidget(covariant WaveformSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId != widget.trackId) {
      _ensureWaveform(widget.trackId);
      _dragFraction = null;
    }
  }

  void _ensureWaveform(String id) {
    if (_cachedTrackId == id && _heights.isNotEmpty) return;
    _cachedTrackId = id;
    final rng = Random(id.hashCode ^ 0x5A17C3);
    _heights = List<double>.generate(_barCount, (i) {
      // Subtle musical envelope so edges taper naturally while center breathes.
      final norm = i / (_barCount - 1);
      final envelope = 0.55 + 0.45 * sin(norm * pi);
      final wave = 0.25 + 0.75 * rng.nextDouble();
      return (wave * envelope).clamp(0.18, 1.0);
    }, growable: false);
  }

  double get _effectiveFraction {
    if (_dragFraction != null) return _dragFraction!;
    final totalMs = widget.duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  double _fractionFromDx(double dx, double width) {
    if (width <= 0) return 0.0;
    return (dx / width).clamp(0.0, 1.0);
  }

  void _commitSeek(double fraction) {
    final totalMs = widget.duration.inMilliseconds;
    if (totalMs <= 0) return;
    widget.onSeek(Duration(milliseconds: (fraction * totalMs).round()));
  }

  @override
  Widget build(BuildContext context) {
    final isDragging = _dragFraction != null;
    final fraction = _effectiveFraction;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final f = _fractionFromDx(d.localPosition.dx, width);
            _commitSeek(f);
          },
          onHorizontalDragStart: (d) {
            setState(() => _dragFraction = _fractionFromDx(d.localPosition.dx, width));
          },
          onHorizontalDragUpdate: (d) {
            setState(() => _dragFraction = _fractionFromDx(d.localPosition.dx, width));
          },
          onHorizontalDragEnd: (_) {
            final f = _dragFraction;
            setState(() => _dragFraction = null);
            if (f != null) _commitSeek(f);
          },
          onHorizontalDragCancel: () {
            setState(() => _dragFraction = null);
          },
          child: SizedBox(
            height: 48,
            width: double.infinity,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _WaveformPainter(
                  heights: _heights,
                  progress: fraction,
                  isDragging: isDragging,
                  activeColor: widget.activeColor,
                  inactiveColor: widget.inactiveColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> heights;
  final double progress;
  final bool isDragging;
  final Color activeColor;
  final Color inactiveColor;

  const _WaveformPainter({
    required this.heights,
    required this.progress,
    required this.isDragging,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (heights.isEmpty || size.width <= 0) return;

    final count = heights.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.54).clamp(2.2, 4.2);
    final maxBarHeight = size.height * 0.62;
    final centerY = size.height / 2;
    final progressX = progress * size.width;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;

    final inactivePaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.fill;

    final radius = Radius.circular(barWidth / 2);

    for (var i = 0; i < count; i++) {
      final cx = i * slotWidth + slotWidth / 2;
      final h = (heights[i] * maxBarHeight).clamp(4.0, maxBarHeight);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, centerY), width: barWidth, height: h),
        radius,
      );
      canvas.drawRRect(rect, cx <= progressX ? activePaint : inactivePaint);
    }

    // Soft accent glow + clear vertical thumb pill at the current playhead/drag position.
    final thumbX = progressX.clamp(3.0, size.width - 3.0);
    final thumbHeight = isDragging ? 32.0 : 24.0;
    final thumbWidth = isDragging ? 4.8 : 3.4;

    final glowPaint = Paint()
      ..color = activeColor.withValues(alpha: isDragging ? 0.55 : 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(thumbX, centerY),
          width: thumbWidth + 4,
          height: thumbHeight + 4,
        ),
        const Radius.circular(6),
      ),
      glowPaint,
    );

    final thumbPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(thumbX, centerY),
          width: thumbWidth,
          height: thumbHeight,
        ),
        const Radius.circular(4),
      ),
      thumbPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.inactiveColor != inactiveColor ||
        oldDelegate.heights != heights;
  }
}
