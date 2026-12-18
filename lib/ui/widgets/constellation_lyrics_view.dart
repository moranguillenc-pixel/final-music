import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/track_item.dart';
import '../../theme/app_themes.dart';

/// Continuous vertical-gliding Constellation Lyrics view.
/// - Words & stars in the active verse remain hidden until the glowing beam
///   reaches each star (progressive reveal).
/// - The spark lands dead-center on the final star (no detached dot).
/// - Instead of cutting between screens, the camera glides smoothly downward
///   as each verse arrives, keeping a continuous connected constellation river.
class ConstellationLyricsView extends StatefulWidget {
  final AppThemeTokens tokens;
  final List<LyricLine> lines;
  final int activeIdx;
  final bool isSynced;
  final bool isPlaying;
  final bool showTranslation;
  final int verseDurationMs;
  final double initialProgress;
  final ValueChanged<int>? onJumpToLine;

  const ConstellationLyricsView({
    super.key,
    required this.tokens,
    required this.lines,
    required this.activeIdx,
    required this.isSynced,
    required this.isPlaying,
    required this.showTranslation,
    required this.verseDurationMs,
    required this.initialProgress,
    this.onJumpToLine,
  });

  @override
  State<ConstellationLyricsView> createState() =>
      _ConstellationLyricsViewState();
}

class _ConstellationLyricsViewState extends State<ConstellationLyricsView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const double _bandHeight = 205.0;

  late final AnimationController _beamCtrl;
  late final AnimationController _cameraCtrl;
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);
  int _lastPaintMs = 0;
  double _cameraFrom = 0.0;
  double _cameraTo = 0.0;
  bool _inForeground = true;

  void _onAnimTick() {
    if (!_inForeground) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final atBoundary = _beamCtrl.value == 0.0 ||
        _beamCtrl.value == 1.0 ||
        _cameraCtrl.value == 1.0;
    // Cap repaints to ~24fps (42ms) to cut 90/120Hz raster & main-thread CPU by ~75%
    if (atBoundary || (nowMs - _lastPaintMs) >= 42) {
      _lastPaintMs = nowMs;
      _paintTick.value++;
    }
  }

  double get _currentCameraVerse =>
      _cameraFrom +
      (_cameraTo - _cameraFrom) *
          Curves.easeInOutCubic.transform(_cameraCtrl.value);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final safeIdx = _safeActiveIdx;
    _cameraFrom = safeIdx.toDouble();
    _cameraTo = safeIdx.toDouble();
    _cameraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
    _beamCtrl = AnimationController(
      vsync: this,
      value: widget.initialProgress.clamp(0.0, 1.0),
    );
    _beamCtrl.addListener(_onAnimTick);
    _cameraCtrl.addListener(_onAnimTick);
    _syncBeamAnimation(resetToInitial: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (_inForeground == fg) return;
    _inForeground = fg;
    if (!fg) {
      _beamCtrl.stop();
      _cameraCtrl.stop();
    } else {
      _syncBeamAnimation(resetToInitial: true);
    }
  }

  int get _safeActiveIdx =>
      (widget.activeIdx >= 0 && widget.activeIdx < widget.lines.length)
          ? widget.activeIdx
          : 0;

  @override
  void didUpdateWidget(covariant ConstellationLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIdx =
        (oldWidget.activeIdx >= 0 && oldWidget.activeIdx < oldWidget.lines.length)
            ? oldWidget.activeIdx
            : 0;
    final newIdx = _safeActiveIdx;
    final verseChanged =
        oldIdx != newIdx || oldWidget.lines.length != widget.lines.length;
    final jumped = (widget.initialProgress - _beamCtrl.value).abs() > 0.24;

    if (verseChanged) {
      // Smoothly glide camera downward/upward from current visual position
      final dist = (newIdx - oldIdx).abs();
      if (dist > 3 || oldWidget.lines.length != widget.lines.length) {
        _cameraFrom = newIdx.toDouble();
        _cameraTo = newIdx.toDouble();
        _cameraCtrl.value = 1.0;
      } else {
        _cameraFrom = _currentCameraVerse;
        _cameraTo = newIdx.toDouble();
        _cameraCtrl.forward(from: 0.0);
      }
      _syncBeamAnimation(resetToInitial: true);
    } else if (jumped) {
      _syncBeamAnimation(resetToInitial: true);
    } else if (oldWidget.isPlaying != widget.isPlaying) {
      _syncBeamAnimation(resetToInitial: false);
    }
  }

  void _syncBeamAnimation({required bool resetToInitial}) {
    if (resetToInitial) {
      _beamCtrl.value = widget.initialProgress.clamp(0.0, 1.0);
    }
    if (!widget.isPlaying || !_inForeground) {
      _beamCtrl.stop();
      return;
    }

    // Vocals typically finish in ~78% of the gap before the next line
    final effectiveSpanMs =
        (widget.verseDurationMs * 0.78).round().clamp(850, 5000);
    final remainingFrac = (1.0 - _beamCtrl.value).clamp(0.0, 1.0);
    final remainingMs =
        (effectiveSpanMs * remainingFrac).round().clamp(120, 5000);

    _beamCtrl.animateTo(
      1.0,
      duration: Duration(milliseconds: remainingMs),
      curve: Curves.easeOutSine,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _beamCtrl.removeListener(_onAnimTick);
    _cameraCtrl.removeListener(_onAnimTick);
    _paintTick.dispose();
    _beamCtrl.dispose();
    _cameraCtrl.dispose();
    super.dispose();
  }

  List<String> _splitIntoStarNodes(String text) {
    final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return const ['♪'];
    final raw = cleaned.split(' ');
    if (raw.length <= 6) return raw;

    final grouped = <String>[];
    const targetGroups = 6;
    final chunkSize = (raw.length / targetGroups).ceil();
    for (var i = 0; i < raw.length; i += chunkSize) {
      final end = math.min(i + chunkSize, raw.length);
      grouped.add(raw.sublist(i, end).join(' '));
    }
    return grouped;
  }

  /// Computes deterministic screen-space star positions for verse [verseIdx]
  /// relative to the current camera [cameraVerse].
  List<Offset> _computeVerseStarPositions({
    required int verseIdx,
    required int count,
    required int textHash,
    required Size size,
    required double cameraVerse,
  }) {
    if (count <= 0) return const [];
    final rng = math.Random(verseIdx * 7919 + textHash + 31);
    final padX = size.width * 0.13;
    final usableW = (size.width - padX * 2).clamp(40.0, double.infinity);
    final bandCenterY =
        (size.height * 0.52) + (verseIdx - cameraVerse) * _bandHeight;
    final amplitude = _bandHeight * 0.23;

    if (count == 1) {
      return [Offset(size.width * 0.5, bandCenterY)];
    }

    final phase = rng.nextDouble() * math.pi * 2;
    return List.generate(count, (i) {
      final frac = i / (count - 1);
      final jitterX = (rng.nextDouble() - 0.5) * (usableW / (count * 6.0));
      final x = (padX + usableW * frac + jitterX)
          .clamp(padX, size.width - padX)
          .toDouble();
      final wave = math.sin(frac * math.pi * 1.6 + phase);
      final zigzag = (i.isEven ? -1.0 : 1.0) * 0.34;
      final y = bandCenterY + (wave * 0.65 + zigzag) * amplitude;
      return Offset(x, y);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    if (widget.lines.isEmpty) {
      return Center(
        child: Text(
          'Sin letras disponibles para esta pista',
          style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
        ),
      );
    }

    final safeIdx = _safeActiveIdx;
    final currentLine = widget.lines[safeIdx];

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragEnd: widget.isSynced && widget.onJumpToLine != null
          ? (details) {
              final vy = details.primaryVelocity ?? 0;
              if (vy < -220 && safeIdx + 1 < widget.lines.length) {
                HapticFeedback.selectionClick();
                widget.onJumpToLine!(safeIdx + 1);
              } else if (vy > 220 && safeIdx > 0) {
                HapticFeedback.selectionClick();
                widget.onJumpToLine!(safeIdx - 1);
              }
            }
          : null,
      child: Column(
        children: [
          // Continuous downward-gliding constellation canvas
          Expanded(
            child: ClipRect(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size =
                      Size(constraints.maxWidth, constraints.maxHeight);

                  return ValueListenableBuilder<int>(
                    valueListenable: _paintTick,
                    builder: (context, _, _) {
                      final camVerse = _currentCameraVerse;
                      final beamP = _beamCtrl.value.clamp(0.0, 1.0);

                      // Only render visible window: 2 previous verses + active verse
                      final minV = math.max(0, safeIdx - 2);
                      final maxV = safeIdx;

                      final layers = <_VerseConstellationData>[];
                      for (var v = minV; v <= maxV; v++) {
                        final line = widget.lines[v];
                        final words = _splitIntoStarNodes(line.text);
                        final pts = _computeVerseStarPositions(
                          verseIdx: v,
                          count: words.length,
                          textHash: line.text.hashCode,
                          size: size,
                          cameraVerse: camVerse,
                        );

                        // Vertical fade so older verses drift softly out the top
                        final relY = (v - camVerse).abs();
                        final verseFade =
                            (1.0 - (relY * 0.48)).clamp(0.0, 1.0);

                        layers.add(_VerseConstellationData(
                          verseIdx: v,
                          words: words,
                          points: pts,
                          progress: v < safeIdx ? 1.0 : beamP,
                          isActive: v == safeIdx,
                          opacity: verseFade,
                        ));
                      }

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: CustomPaint(
                              size: size,
                              painter: _ContinuousConstellationPainter(
                                layers: layers,
                                cameraVerse: camVerse,
                                primaryColor: t.primary,
                                starColor: t.textPrimary,
                              ),
                            ),
                          ),
                          // Word labels — appear ONLY when the beam reaches each star!
                          for (final layer in layers)
                            if (layer.opacity > 0.04)
                              ..._buildLayerLabels(t, layer, size),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),

          // Optional Spanish translation beneath constellation
          if (widget.showTranslation &&
              currentLine.translation != null &&
              currentLine.translation!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text(
                currentLine.translation!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.bodyFont(TextStyle(
                  fontSize: 13.5,
                  fontStyle: FontStyle.italic,
                  color: t.secondary.withValues(alpha: 0.92),
                )),
              ),
            ),

          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              widget.isSynced
                  ? 'DESLIZA VERTICALMENTE PARA SALTAR DE VERSO'
                  : 'AVANCE ESTIMADO • USA ≡ LISTA PARA VER COMPLETA',
              style: t.monoFont(TextStyle(
                fontSize: 9,
                letterSpacing: 1.3,
                color: t.textMuted.withValues(alpha: 0.5),
              )),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLayerLabels(
    AppThemeTokens t,
    _VerseConstellationData layer,
    Size canvasSize,
  ) {
    final widgets = <Widget>[];
    final count = layer.points.length;
    final segments = math.max(1, count - 1);
    final exactCursor = count <= 1 ? 0.0 : layer.progress * segments;
    final activeWordIdx = exactCursor.round().clamp(0, count - 1);

    for (var i = 0; i < count; i++) {
      final pt = layer.points[i];
      if (pt.dy < -36 || pt.dy > canvasSize.height + 36) continue;

      // Progressive reveal: word is INVISIBLE (0.0) until the beam arrives!
      final double wordReveal;
      if (!layer.isActive) {
        wordReveal = 1.0;
      } else if (count == 1) {
        wordReveal = 1.0;
      } else {
        // Smooth 0 -> 1 fade right as cursor crosses (i - 0.18) .. (i + 0.05)
        wordReveal = ((exactCursor - (i - 0.18)) / 0.23).clamp(0.0, 1.0);
      }

      if (wordReveal <= 0.01) continue;

      final isCurrent = layer.isActive && i == activeWordIdx;
      final placeAbove = i.isEven;
      const labelWidth = 114.0;
      final double left = (pt.dx - labelWidth / 2)
          .clamp(4.0, math.max(4.0, canvasSize.width - labelWidth - 4.0))
          .toDouble();
      final double top = placeAbove ? (pt.dy - 33.0) : (pt.dy + 13.0);

      final finalAlpha = (wordReveal *
              layer.opacity *
              (layer.isActive ? (isCurrent ? 1.0 : 0.84) : 0.45))
          .clamp(0.0, 1.0);

      final scale = layer.isActive
          ? (isCurrent ? 1.12 : (0.92 + 0.08 * wordReveal))
          : 0.94;

      widgets.add(
        Positioned(
          left: left,
          top: top,
          width: labelWidth,
          child: IgnorePointer(
            ignoring: !layer.isActive,
            child: Opacity(
              opacity: finalAlpha,
              child: Transform.scale(
                scale: scale,
                child: Text(
                  layer.words[i],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.headingFont(TextStyle(
                    fontSize: isCurrent ? 15.5 : 13.0,
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                    color: isCurrent ? Colors.white : t.textPrimary,
                    height: 1.15,
                    shadows: [
                      Shadow(
                        color: isCurrent
                            ? t.primary.withValues(alpha: 0.88)
                            : Colors.black.withValues(alpha: 0.82),
                        blurRadius: isCurrent ? 12 : 7,
                      ),
                    ],
                  )),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}

class _VerseConstellationData {
  final int verseIdx;
  final List<String> words;
  final List<Offset> points;
  final double progress;
  final bool isActive;
  final double opacity;

  const _VerseConstellationData({
    required this.verseIdx,
    required this.words,
    required this.points,
    required this.progress,
    required this.isActive,
    required this.opacity,
  });
}

class _ContinuousConstellationPainter extends CustomPainter {
  final List<_VerseConstellationData> layers;
  final double cameraVerse;
  final Color primaryColor;
  final Color starColor;

  const _ContinuousConstellationPainter({
    required this.layers,
    required this.cameraVerse,
    required this.primaryColor,
    required this.starColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle radial nebula aura
    final nebulaRect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      nebulaRect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.78,
          colors: [
            primaryColor.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(nebulaRect),
    );

    // 2. Ambient background dust stars scrolling with subtle parallax
    final rng = math.Random(4242);
    final dustPaint = Paint();
    final parallaxY = (cameraVerse * 48.0) % size.height;
    for (var i = 0; i < 22; i++) {
      final sx = rng.nextDouble() * size.width;
      final rawY = (rng.nextDouble() * size.height - parallaxY) % size.height;
      final sy = rawY < 0 ? rawY + size.height : rawY;
      final r = 0.7 + rng.nextDouble() * 1.1;
      dustPaint.color =
          starColor.withValues(alpha: 0.14 + rng.nextDouble() * 0.22);
      canvas.drawCircle(Offset(sx, sy), r, dustPaint);
    }

    // 3. Delicate vertical thread connecting consecutive verses
    for (var k = 1; k < layers.length; k++) {
      final prev = layers[k - 1];
      final curr = layers[k];
      if (prev.points.isEmpty || curr.points.isEmpty) continue;
      final bridgeAlpha = math.min(prev.opacity, curr.opacity) * 0.24;
      if (bridgeAlpha <= 0.01) continue;
      canvas.drawLine(
        prev.points.last,
        curr.points.first,
        Paint()
          ..color = starColor.withValues(alpha: bridgeAlpha)
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Draw each verse constellation progressively
    for (final layer in layers) {
      if (layer.points.isEmpty || layer.opacity <= 0.02) continue;
      final pts = layer.points;
      final segments = pts.length - 1;
      final p = layer.progress.clamp(0.0, 1.0);
      final exactCursor = segments > 0 ? p * segments : 0.0;
      final baseAlpha = layer.isActive ? layer.opacity : (layer.opacity * 0.42);

      // Progressive glowing polyline (only drawn up to exactCursor!)
      if (segments > 0 && p > 0.002) {
        final litPath = Path()..moveTo(pts.first.dx, pts.first.dy);
        final fullSegs = exactCursor.floor().clamp(0, segments);
        for (var i = 1; i <= fullSegs; i++) {
          litPath.lineTo(pts[i].dx, pts[i].dy);
        }

        Offset headPoint;
        if (p >= 0.985 || fullSegs >= segments) {
          // Snap cleanly onto the final star so the dot NEVER floats detached
          headPoint = pts.last;
          litPath.lineTo(pts.last.dx, pts.last.dy);
        } else {
          final frac = exactCursor - fullSegs;
          headPoint = Offset.lerp(pts[fullSegs], pts[fullSegs + 1], frac)!;
          litPath.lineTo(headPoint.dx, headPoint.dy);
        }

        canvas.drawPath(
          litPath,
          Paint()
            ..color = primaryColor.withValues(alpha: 0.36 * baseAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

        canvas.drawPath(
          litPath,
          Paint()
            ..color = starColor.withValues(alpha: 0.88 * baseAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

        // Draw travelling comet spark ONLY while in transit between stars
        // (once within 6px of a star, it merges cleanly into that star)
        if (layer.isActive) {
          final nearestStar = pts[exactCursor.round().clamp(0, pts.length - 1)];
          if ((headPoint - nearestStar).distance > 6.0) {
            canvas.drawCircle(
              headPoint,
              7.5,
              Paint()..color = primaryColor.withValues(alpha: 0.34),
            );
            canvas.drawCircle(
              headPoint,
              3.0,
              Paint()..color = Colors.white,
            );
          }
        }
      }

      // Star nodes: ONLY revealed once the beam reaches each star!
      final activeStarIdx = exactCursor.round().clamp(0, pts.length - 1);
      for (var i = 0; i < pts.length; i++) {
        final double reveal = !layer.isActive
            ? 1.0
            : (segments == 0
                ? 1.0
                : ((exactCursor - (i - 0.14)) / 0.18).clamp(0.0, 1.0));
        if (reveal <= 0.01) continue;

        final pt = pts[i];
        final isCurrent = layer.isActive && i == activeStarIdx;
        final a = baseAlpha * reveal;

        if (isCurrent) {
          canvas.drawCircle(
            pt,
            13.0 * reveal,
            Paint()..color = primaryColor.withValues(alpha: 0.35 * a),
          );
          canvas.drawCircle(
            pt,
            5.4 * reveal,
            Paint()..color = primaryColor.withValues(alpha: a),
          );
          canvas.drawCircle(
            pt,
            2.7 * reveal,
            Paint()..color = Colors.white.withValues(alpha: a),
          );
        } else {
          canvas.drawCircle(
            pt,
            7.8 * reveal,
            Paint()..color = starColor.withValues(alpha: 0.22 * a),
          );
          canvas.drawCircle(
            pt,
            3.3 * reveal,
            Paint()..color = starColor.withValues(alpha: a),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ContinuousConstellationPainter old) {
    if ((old.cameraVerse - cameraVerse).abs() > 0.004) return true;
    if (old.layers.length != layers.length) return true;
    if (old.primaryColor != primaryColor || old.starColor != starColor) {
      return true;
    }
    if (layers.isNotEmpty && old.layers.isNotEmpty) {
      final a = layers.last;
      final b = old.layers.last;
      if (a.verseIdx != b.verseIdx) return true;
      if ((a.progress - b.progress).abs() > 0.008) return true;
    }
    return false;
  }
}
