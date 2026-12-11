import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Reusable symmetric mirrored spectrum visualizer with adaptive theme gradient.
///
/// Battery & GPU safe:
/// - Lives inside a [RepaintBoundary] so ticks never dirty surrounding widgets.
/// - Avoids heavy per-frame [MaskFilter.blur]; uses a lightweight wider low-alpha
///   glow pass underneath each crisp core bar.
/// - Automatically stops its [AnimationController] when [isPlaying] is false
///   (after smoothly collapsing to a flat baseline) or when the app enters
///   [AppLifecycleState.paused] / [AppLifecycleState.inactive].
class AudioSpectrumVisualizer extends StatefulWidget {
  final bool isPlaying;
  final String trackId;
  final Color secondaryColor;
  final Color primaryColor;
  final Color brightAccentColor;
  final int barCount;
  final double height;

  const AudioSpectrumVisualizer({
    super.key,
    required this.isPlaying,
    required this.trackId,
    required this.secondaryColor,
    required this.primaryColor,
    required this.brightAccentColor,
    this.barCount = 40,
    this.height = 180,
  });

  @override
  State<AudioSpectrumVisualizer> createState() =>
      _AudioSpectrumVisualizerState();
}

class _AudioSpectrumVisualizerState extends State<AudioSpectrumVisualizer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  late List<double> _bars;
  late List<double> _barPhases;
  late List<double> _barFreqs;
  late List<double> _barEnvelope;

  bool _appResumed = true;
  double _energy = 0.0;
  double _phaseTime = 0.0;
  int _lastTickMicros = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bars = List<double>.filled(widget.barCount, 0.0);
    _initHarmonicProfile(widget.trackId);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..addListener(_onTick);

    if (widget.isPlaying) {
      _energy = 0.35;
      _startAnimation();
    }
  }

  void _initHarmonicProfile(String seedKey) {
    final rng = math.Random(seedKey.hashCode ^ 0x5F3759DF);
    final n = widget.barCount;
    _barPhases = List<double>.generate(n, (_) => rng.nextDouble() * math.pi * 2);
    _barFreqs = List<double>.generate(n, (i) {
      final norm = i / (n - 1);
      // Lower frequencies move with deeper pulse; outer/high bands shimmer faster.
      return 2.1 + norm * 3.8 + rng.nextDouble() * 1.3;
    });
    _barEnvelope = List<double>.generate(n, (i) {
      // Smooth bell curve peaking in the center-low/mid range and tapering at edges.
      final x = (i / (n - 1)) * 2.0 - 1.0; // -1 .. +1
      final bell = math.exp(-x * x * 1.85);
      final shoulder = 0.18 + 0.82 * bell;
      return shoulder.clamp(0.16, 1.0);
    });
  }

  void _startAnimation() {
    if (!_appResumed) return;
    _lastTickMicros = DateTime.now().microsecondsSinceEpoch;
    if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  void _stopAnimation() {
    if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  void _onTick() {
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final rawDt = (nowMicros - _lastTickMicros) / 1000000.0;
    _lastTickMicros = nowMicros;
    final dt = rawDt.clamp(0.001, 0.05);

    if (widget.isPlaying && _appResumed) {
      _energy = (_energy + dt * 3.6).clamp(0.0, 1.0);
      _phaseTime += dt;
    } else {
      _energy = (_energy - dt * 4.2).clamp(0.0, 1.0);
      _phaseTime += dt * 0.35;
    }

    // Multi-band organic harmonic synthesis (sub-bass beat + mid wave + shimmer).
    final beat = 0.5 + 0.5 * math.sin(_phaseTime * 4.6);
    final groove = 0.5 + 0.5 * math.sin(_phaseTime * 2.3 + 1.1);
    final n = _bars.length;

    for (var i = 0; i < n; i++) {
      final norm = i / (n - 1);
      final w1 = 0.5 + 0.5 * math.sin(_phaseTime * _barFreqs[i] + _barPhases[i]);
      final w2 = 0.5 +
          0.5 *
              math.sin(_phaseTime * (_barFreqs[i] * 1.63) -
                  norm * 5.2 +
                  _barPhases[i] * 0.7);
      final w3 = 0.5 + 0.5 * math.cos(_phaseTime * 7.2 + i * 0.45);

      final harmonic = (w1 * 0.46 + w2 * 0.34 + w3 * 0.20) *
          (0.68 + 0.32 * (beat * 0.65 + groove * 0.35));

      final target = (harmonic * _barEnvelope[i] * _energy).clamp(0.0, 1.0);
      // Exponential smoothing for liquid motion without abrupt jumps.
      final alpha = widget.isPlaying ? 0.24 : 0.30;
      _bars[i] = _bars[i] + (target - _bars[i]) * alpha;
    }

    // Once collapsed to a flat line while paused, stop the ticker to save battery.
    if (!widget.isPlaying && _energy <= 0.001) {
      var maxBar = 0.0;
      for (final b in _bars) {
        if (b > maxBar) maxBar = b;
      }
      if (maxBar <= 0.006) {
        for (var i = 0; i < _bars.length; i++) {
          _bars[i] = 0.0;
        }
        _stopAnimation();
      }
    }
  }

  @override
  void didUpdateWidget(covariant AudioSpectrumVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.barCount != widget.barCount) {
      _bars = List<double>.filled(widget.barCount, 0.0);
      _initHarmonicProfile(widget.trackId);
    } else if (oldWidget.trackId != widget.trackId) {
      _initHarmonicProfile(widget.trackId);
    }

    if (widget.isPlaying && _appResumed) {
      _startAnimation();
    } else if (!widget.isPlaying && _appResumed && _energy > 0.001) {
      // Allow smooth collapse to flat baseline before stopping.
      _startAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    if (!resumed) {
      _stopAnimation();
    } else if (widget.isPlaying) {
      _startAnimation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: CustomPaint(
          painter: _SpectrumPainter(
            repaint: _controller,
            bars: _bars,
            secondaryColor: widget.secondaryColor,
            primaryColor: widget.primaryColor,
            brightAccentColor: widget.brightAccentColor,
          ),
        ),
      ),
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  final List<double> bars;
  final Color secondaryColor;
  final Color primaryColor;
  final Color brightAccentColor;

  _SpectrumPainter({
    required Listenable repaint,
    required this.bars,
    required this.secondaryColor,
    required this.primaryColor,
    required this.brightAccentColor,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || bars.isEmpty) return;

    final rect = Offset.zero & size;
    final centerY = size.height * 0.5;
    final maxHalfHeight = (size.height * 0.46).clamp(8.0, size.height * 0.48);

    final gradientShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      stops: const [0.0, 0.52, 1.0],
      colors: [secondaryColor, primaryColor, brightAccentColor],
    ).createShader(rect);

    // Subtle center baseline so paused state looks clean & intentional.
    final baselinePaint = Paint()
      ..shader = gradientShader
      ..color = Colors.white.withValues(alpha: 0.24)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      baselinePaint,
    );

    final n = bars.length;
    final step = size.width / n;
    final coreWidth = (step * 0.48).clamp(2.2, 6.0);
    final glowWidth = coreWidth * 2.5;

    // Lightweight GPU-friendly glow pass (no MaskFilter.blur shader cost).
    final outerGlowPaint = Paint()
      ..shader = gradientShader
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = glowWidth
      ..strokeCap = StrokeCap.round;

    final midGlowPaint = Paint()
      ..shader = gradientShader
      ..color = Colors.white.withValues(alpha: 0.24)
      ..strokeWidth = coreWidth * 1.65
      ..strokeCap = StrokeCap.round;

    final corePaint = Paint()
      ..shader = gradientShader
      ..strokeWidth = coreWidth
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < n; i++) {
      final amp = bars[i].clamp(0.0, 1.0);
      final x = (i + 0.5) * step;
      final halfH = 1.6 + amp * maxHalfHeight;
      final top = Offset(x, centerY - halfH);
      final bottom = Offset(x, centerY + halfH);

      if (amp > 0.02) {
        canvas.drawLine(top, bottom, outerGlowPaint);
        canvas.drawLine(top, bottom, midGlowPaint);
      }
      canvas.drawLine(top, bottom, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumPainter oldDelegate) {
    return oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.brightAccentColor != brightAccentColor ||
        oldDelegate.bars.length != bars.length;
  }
}
