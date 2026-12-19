import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lightweight, lifecycle-aware equalizer bars that automatically stop()
/// when paused or when the app moves to the background.
class MicroEqualizer extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double width;
  final double height;
  final int barCount;

  const MicroEqualizer({
    super.key,
    required this.isPlaying,
    required this.color,
    this.width = 18,
    this.height = 14,
    this.barCount = 4,
  });

  @override
  State<MicroEqualizer> createState() => _MicroEqualizerState();
}

class _MicroEqualizerState extends State<MicroEqualizer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant MicroEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active != _appActive) {
      _appActive = active;
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    if (widget.isPlaying && _appActive) {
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
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _EqBarsPainter(
              progress: _ctrl.value,
              isPlaying: widget.isPlaying && _appActive,
              color: widget.color,
              barCount: widget.barCount,
            ),
          ),
        ),
      ),
    );
  }
}

class _EqBarsPainter extends CustomPainter {
  final double progress;
  final bool isPlaying;
  final Color color;
  final int barCount;

  const _EqBarsPainter({
    required this.progress,
    required this.isPlaying,
    required this.color,
    required this.barCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.fill;

    final gap = size.width / (barCount * 2 - 1);
    final barW = gap;
    const phases = [0.0, 1.3, 2.5, 0.7, 1.9];
    const resting = [0.42, 0.78, 0.55, 0.35, 0.65];

    for (var i = 0; i < barCount; i++) {
      final frac = isPlaying
          ? 0.28 + 0.72 * (0.5 + 0.5 * math.sin(progress * math.pi * 2 + phases[i % phases.length]))
          : resting[i % resting.length];
      final h = (size.height * frac).clamp(2.5, size.height);
      final x = i * (barW + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, barW, h),
        Radius.circular(barW * 0.45),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_EqBarsPainter old) =>
      old.progress != progress || old.isPlaying != isPlaying || old.color != color;
}

class AnimatedPlayPauseIcon extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double size;

  const AnimatedPlayPauseIcon({
    super.key,
    required this.isPlaying,
    required this.color,
    this.size = 24,
  });

  @override
  State<AnimatedPlayPauseIcon> createState() => _AnimatedPlayPauseIconState();
}

class _AnimatedPlayPauseIconState extends State<AnimatedPlayPauseIcon>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    if (!_inForeground && _ctrl.isAnimating) {
      _ctrl.value = widget.isPlaying ? 1.0 : 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedPlayPauseIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (!_inForeground) {
        _ctrl.value = widget.isPlaying ? 1.0 : 0.0;
        return;
      }
      if (widget.isPlaying) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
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
    return AnimatedIcon(
      icon: AnimatedIcons.play_pause,
      progress: _ctrl,
      color: widget.color,
      size: widget.size,
    );
  }
}
