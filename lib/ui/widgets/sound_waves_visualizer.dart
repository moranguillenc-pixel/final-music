import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fullscreen reactive sound-waves visualizer.
///
/// On Android, attaches to native `android.media.audiofx.Visualizer` via
/// EventChannel for real-time FFT reactivity (32 log-spaced bands).
/// Automatically falls back to a smooth harmonic Bézier wave generator if
/// RECORD_AUDIO permission is denied, on Linux Desktop, or if the device ROM
/// emits all-zero FFT frames while audio is playing.
///
/// Battery-safe: immediately cancels the native Visualizer stream and stops
/// its AnimationController whenever [isPlaying] is false or the app leaves
/// the foreground (`AppLifecycleState.paused`/`inactive`/`hidden`/`detached`).
class SoundWavesVisualizer extends StatefulWidget {
  final bool isPlaying;
  final int? audioSessionId;
  final Color primaryColor;
  final Color secondaryColor;
  final Color highlightColor;
  final Color backgroundColor;
  final String trackSeed;

  const SoundWavesVisualizer({
    super.key,
    required this.isPlaying,
    required this.audioSessionId,
    required this.primaryColor,
    required this.secondaryColor,
    required this.highlightColor,
    required this.backgroundColor,
    required this.trackSeed,
  });

  @override
  State<SoundWavesVisualizer> createState() => _SoundWavesVisualizerState();
}

class _SoundWavesVisualizerState extends State<SoundWavesVisualizer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _methodChannel =
      MethodChannel('com.carlitos.music/visualizer/methods');
  static const _eventChannel =
      EventChannel('com.carlitos.music/visualizer/events');
  static const int _bandCount = 32;
  static bool _permissionAskedThisSession = false;

  late final AnimationController _ticker;
  StreamSubscription<dynamic>? _fftSub;

  final List<double> _targetBands = List<double>.filled(_bandCount, 0.0);
  final List<double> _displayBands = List<double>.filled(_bandCount, 0.0);

  double _phase = 0.0;
  double _energy = 0.0;
  bool _inForeground = true;
  bool _canAnimate = true;
  bool _usingRealFft = false;
  DateTime? _lastNonZeroFftAt;
  DateTime? _fftStartedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..addListener(_onTick);

    if (widget.isPlaying) {
      _startAll();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final allow = !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context);
    if (allow != _canAnimate) {
      _canAnimate = allow;
      if (_canAnimate && _inForeground && widget.isPlaying) {
        _startAll();
      } else {
        _stopAll();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    if (_inForeground && _canAnimate && widget.isPlaying) {
      _startAll();
    } else {
      _stopAll();
    }
  }

  @override
  void didUpdateWidget(covariant SoundWavesVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sessionChanged = oldWidget.audioSessionId != widget.audioSessionId;
    if (widget.isPlaying && _inForeground) {
      if (!oldWidget.isPlaying || !_ticker.isAnimating) {
        _startAll();
      } else if (sessionChanged) {
        unawaited(_restartFftStream());
      }
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      // Stop native FFT immediately, let visual decay gracefully to flat
      _stopFftStream();
    }
  }

  void _startAll() {
    if (!_canAnimate || !_inForeground) return;
    if (!_ticker.isAnimating) {
      _ticker.repeat();
    }
    unawaited(_startFftStream());
  }

  void _stopAll() {
    _stopFftStream();
    if (_ticker.isAnimating) {
      _ticker.stop();
    }
  }

  Future<void> _restartFftStream() async {
    _stopFftStream();
    await _startFftStream();
  }

  Future<void> _startFftStream() async {
    if (!Platform.isAndroid || !widget.isPlaying || !_inForeground) return;
    if (_fftSub != null) return;

    try {
      bool granted =
          await _methodChannel.invokeMethod<bool>('hasPermission') ?? false;
      if (!granted && !_permissionAskedThisSession) {
        _permissionAskedThisSession = true;
        granted =
            await _methodChannel.invokeMethod<bool>('requestPermission') ??
                false;
      }
      if (!granted || !mounted || !widget.isPlaying || !_inForeground) {
        _usingRealFft = false;
        return;
      }

      _fftStartedAt = DateTime.now();
      _lastNonZeroFftAt = null;
      final sessionId = widget.audioSessionId ?? 0;

      _fftSub = _eventChannel.receiveBroadcastStream(
        {'sessionId': sessionId},
      ).listen(
        (dynamic event) {
          if (event is! List) return;
          double maxVal = 0.0;
          final len = math.min(event.length, _bandCount);
          for (int i = 0; i < len; i++) {
            final v = ((event[i] as num).toDouble()).clamp(0.0, 1.0);
            _targetBands[i] = v;
            if (v > maxVal) maxVal = v;
          }
          if (maxVal > 0.03) {
            _lastNonZeroFftAt = DateTime.now();
            _usingRealFft = true;
          }
        },
        onError: (_) {
          _usingRealFft = false;
          _stopFftStream();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _usingRealFft = false;
    }
  }

  void _stopFftStream() {
    final sub = _fftSub;
    _fftSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    _usingRealFft = false;
  }

  void _onTick() {
    if (!_inForeground) return;
    final now = DateTime.now();

    // Detect silent/all-zero FFT on devices like Honor/MagicOS after 1.5s
    bool fftActive = _usingRealFft;
    if (fftActive && _lastNonZeroFftAt != null) {
      if (now.difference(_lastNonZeroFftAt!).inMilliseconds > 1500) {
        fftActive = false;
      }
    } else if (_fftStartedAt != null &&
        _lastNonZeroFftAt == null &&
        now.difference(_fftStartedAt!).inMilliseconds > 1500) {
      fftActive = false;
    }

    final seedHash = widget.trackSeed.hashCode.abs();
    final baseSpeed = 0.045 + (seedHash % 7) * 0.004;

    if (widget.isPlaying) {
      _phase += baseSpeed;
      if (!fftActive) {
        // Smooth harmonic fallback waves
        final beat = 0.55 +
            0.30 * math.sin(_phase * 2.1 + seedHash * 0.1) +
            0.15 * math.cos(_phase * 3.7);
        for (int i = 0; i < _bandCount; i++) {
          final normX = i / (_bandCount - 1);
          final env = math.sin(normX * math.pi);
          final waveA = math.sin(_phase * 1.9 + normX * 6.5 + (seedHash % 11));
          final waveB = math.cos(_phase * 3.1 - normX * 9.0 + i * 0.25);
          final raw =
              ((0.32 + 0.38 * waveA.abs() + 0.22 * waveB.abs()) * env * beat)
                  .clamp(0.05, 0.95);
          _targetBands[i] = raw;
        }
      }
    } else {
      for (int i = 0; i < _bandCount; i++) {
        _targetBands[i] = 0.0;
      }
    }

    double sum = 0.0;
    double maxDisp = 0.0;
    for (int i = 0; i < _bandCount; i++) {
      final target = _targetBands[i];
      final current = _displayBands[i];
      // Fast attack, smooth release
      final lerp = target > current ? 0.34 : 0.16;
      final next = current + (target - current) * lerp;
      _displayBands[i] = next < 0.004 ? 0.0 : next;
      sum += _displayBands[i];
      if (_displayBands[i] > maxDisp) maxDisp = _displayBands[i];
    }
    _energy = sum / _bandCount;

    // Once paused and decayed to flat, stop ticker to save 100% battery
    if (!widget.isPlaying && maxDisp < 0.008) {
      if (_ticker.isAnimating) {
        _ticker.stop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopFftStream();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ticker,
        builder: (context, _) {
          return CustomPaint(
            painter: _SoundWavesPainter(
              bands: _displayBands,
              phase: _phase,
              energy: _energy,
              primary: widget.primaryColor,
              secondary: widget.secondaryColor,
              highlight: widget.highlightColor,
              background: widget.backgroundColor,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _SoundWavesPainter extends CustomPainter {
  final List<double> bands;
  final double phase;
  final double energy;
  final Color primary;
  final Color secondary;
  final Color highlight;
  final Color background;

  _SoundWavesPainter({
    required this.bands,
    required this.phase,
    required this.energy,
    required this.primary,
    required this.secondary,
    required this.highlight,
    required this.background,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cy = h * 0.50;

    // 1. Subtle breathing ambient aura in center reacting to bass/energy
    final bass = bands.isNotEmpty
        ? (bands[0] + bands[1] + bands[2] + bands[3]) / 4.0
        : 0.0;
    final pulseRadius = math.max(w, h) * (0.34 + 0.14 * bass);
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primary.withValues(alpha: (0.14 + 0.16 * energy).clamp(0.06, 0.34)),
          secondary.withValues(alpha: (0.06 + 0.08 * bass).clamp(0.02, 0.16)),
          background.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(
        Rect.fromCircle(center: Offset(w * 0.5, cy), radius: pulseRadius),
      );
    canvas.drawCircle(Offset(w * 0.5, cy), pulseRadius, auraPaint);

    // 2. Mirrored thin spectrum bars along the horizon line (subtle depth layer)
    final barCount = bands.length;
    final barGap = w / (barCount + 2);
    final maxBarH = h * 0.24;
    final barPaint = Paint()..strokeCap = StrokeCap.round;

    for (int i = 0; i < barCount; i++) {
      final x = barGap * (i + 1.5);
      final t = i / (barCount - 1);
      final val = bands[i];
      final barH = math.max(2.0, val * maxBarH);
      final col = Color.lerp(secondary, primary, t)!;

      // Soft outer glow pass (no heavy MaskFilter.blur)
      barPaint
        ..color = col.withValues(alpha: 0.14)
        ..strokeWidth = (barGap * 0.52).clamp(3.0, 8.0);
      canvas.drawLine(Offset(x, cy - barH), Offset(x, cy + barH), barPaint);

      // Crisp inner bar
      barPaint
        ..color = col.withValues(alpha: 0.38)
        ..strokeWidth = (barGap * 0.22).clamp(1.6, 3.6);
      canvas.drawLine(Offset(x, cy - barH), Offset(x, cy + barH), barPaint);
    }

    // 3. Three layered flowing Bézier sound waves
    _drawWaveLayer(
      canvas: canvas,
      size: size,
      cy: cy,
      amplitudeScale: h * 0.26,
      phaseShift: phase * 0.85,
      freqMult: 1.0,
      strokeWidth: 3.0,
      glowWidth: 11.0,
      colors: [secondary, primary, highlight],
      fillAlpha: 0.12,
      lineAlpha: 0.92,
      invert: false,
    );

    _drawWaveLayer(
      canvas: canvas,
      size: size,
      cy: cy,
      amplitudeScale: h * 0.20,
      phaseShift: -phase * 1.15 + 1.4,
      freqMult: 1.35,
      strokeWidth: 2.2,
      glowWidth: 8.0,
      colors: [highlight, primary, secondary],
      fillAlpha: 0.08,
      lineAlpha: 0.72,
      invert: true,
    );

    _drawWaveLayer(
      canvas: canvas,
      size: size,
      cy: cy,
      amplitudeScale: h * 0.13,
      phaseShift: phase * 1.6 + 2.8,
      freqMult: 1.85,
      strokeWidth: 1.4,
      glowWidth: 5.0,
      colors: [primary, highlight, secondary],
      fillAlpha: 0.0,
      lineAlpha: 0.45,
      invert: false,
    );

    // 4. Delicate center horizon thread
    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          primary.withValues(alpha: 0.0),
          primary.withValues(alpha: 0.28 + 0.22 * energy),
          primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, cy - 1, w, 2))
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, cy), Offset(w, cy), linePaint);
  }

  void _drawWaveLayer({
    required Canvas canvas,
    required Size size,
    required double cy,
    required double amplitudeScale,
    required double phaseShift,
    required double freqMult,
    required double strokeWidth,
    required double glowWidth,
    required List<Color> colors,
    required double fillAlpha,
    required double lineAlpha,
    required bool invert,
  }) {
    final w = size.width;
    const samples = 48;
    final pts = <Offset>[];
    final dir = invert ? -1.0 : 1.0;

    for (int i = 0; i <= samples; i++) {
      final norm = i / samples;
      final x = norm * w;
      // Smooth Hann window so wave edges taper cleanly at screen borders
      final edgeEnv = math.pow(math.sin(norm * math.pi), 1.35).toDouble();
      final bandIdx = (norm * (bands.length - 1)).clamp(0.0, bands.length - 1.0);
      final b0 = bandIdx.floor();
      final b1 = math.min(b0 + 1, bands.length - 1);
      final frac = bandIdx - b0;
      final bandVal = bands[b0] * (1.0 - frac) + bands[b1] * frac;

      final carrier = math.sin(norm * math.pi * 4.0 * freqMult + phaseShift);
      final harmonic =
          0.35 * math.cos(norm * math.pi * 7.5 * freqMult - phaseShift * 1.3);
      final amp = (0.04 + bandVal * 0.96) * amplitudeScale * edgeEnv;
      final y = cy + dir * (carrier + harmonic) * amp;
      pts.add(Offset(x, y));
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);

    final rect = Rect.fromLTWH(0, cy - amplitudeScale, w, amplitudeScale * 2);

    if (fillAlpha > 0) {
      final fillPath = Path.from(path)
        ..lineTo(w, cy)
        ..lineTo(0, cy)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          colors: colors.map((c) => c.withValues(alpha: fillAlpha)).toList(),
        ).createShader(rect)
        ..style = PaintingStyle.fill;
      canvas.drawPath(fillPath, fillPaint);
    }

    // Soft outer glow stroke
    final glowPaint = Paint()
      ..shader = LinearGradient(
        colors: colors.map((c) => c.withValues(alpha: 0.22)).toList(),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = glowWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, glowPaint);

    // Crisp core wave stroke
    final corePaint = Paint()
      ..shader = LinearGradient(
        colors: colors.map((c) => c.withValues(alpha: lineAlpha)).toList(),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, corePaint);
  }

  @override
  bool shouldRepaint(covariant _SoundWavesPainter oldDelegate) => true;
}
