import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/track_item.dart';
import '../../theme/app_themes.dart';

/// Pure, full-canvas Constellation Lyrics view.
/// Drives a smooth 60fps star-by-star beam across each verse using an internal
/// AnimationController that pauses automatically whenever playback pauses.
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _beamCtrl;

  @override
  void initState() {
    super.initState();
    _beamCtrl = AnimationController(
      vsync: this,
      value: widget.initialProgress.clamp(0.0, 1.0),
    );
    _syncAnimation(resetToInitial: true);
  }

  @override
  void didUpdateWidget(covariant ConstellationLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final verseChanged = oldWidget.activeIdx != widget.activeIdx ||
        oldWidget.lines.length != widget.lines.length;
    final jumped =
        (widget.initialProgress - _beamCtrl.value).abs() > 0.22;

    if (verseChanged || jumped) {
      _syncAnimation(resetToInitial: true);
    } else if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation(resetToInitial: false);
    }
  }

  void _syncAnimation({required bool resetToInitial}) {
    if (resetToInitial) {
      _beamCtrl.value = widget.initialProgress.clamp(0.0, 1.0);
    }
    if (!widget.isPlaying) {
      _beamCtrl.stop();
      return;
    }

    // Vocals typically finish in ~78% of the gap before the next timestamp
    final effectiveSpanMs = (widget.verseDurationMs * 0.78).round().clamp(900, 5200);
    final remainingFrac = (1.0 - _beamCtrl.value).clamp(0.0, 1.0);
    final remainingMs = (effectiveSpanMs * remainingFrac).round().clamp(140, 5200);

    _beamCtrl.animateTo(
      1.0,
      duration: Duration(milliseconds: remainingMs),
      curve: Curves.easeOutSine,
    );
  }

  @override
  void dispose() {
    _beamCtrl.dispose();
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

  List<Offset> _computeStarPositions(int count, int seed, Size size) {
    if (count <= 0) return const [];
    final rng = math.Random(seed * 7919 + 31);
    final padX = size.width * 0.13;
    final usableW = (size.width - padX * 2).clamp(40.0, double.infinity);
    final centerY = size.height * 0.50;
    final amplitude = size.height * 0.22;

    if (count == 1) {
      return [Offset(size.width * 0.5, centerY)];
    }

    final phase = rng.nextDouble() * math.pi * 2;
    return List.generate(count, (i) {
      final frac = i / (count - 1);
      final jitterX = (rng.nextDouble() - 0.5) * (usableW / (count * 5.5));
      final x = (padX + usableW * frac + jitterX)
          .clamp(padX, size.width - padX)
          .toDouble();
      final wave = math.sin(frac * math.pi * 1.65 + phase);
      final zigzag = (i.isEven ? -1.0 : 1.0) * 0.35;
      final y = (centerY + (wave * 0.65 + zigzag) * amplitude)
          .clamp(size.height * 0.22, size.height * 0.78)
          .toDouble();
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

    final safeIdx =
        (widget.activeIdx >= 0 && widget.activeIdx < widget.lines.length)
            ? widget.activeIdx
            : 0;
    final currentLine = widget.lines[safeIdx];
    final nodes = _splitIntoStarNodes(currentLine.text);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: widget.isSynced && widget.onJumpToLine != null
          ? (details) {
              final vx = details.primaryVelocity ?? 0;
              if (vx < -220 && safeIdx + 1 < widget.lines.length) {
                HapticFeedback.selectionClick();
                widget.onJumpToLine!(safeIdx + 1);
              } else if (vx > 220 && safeIdx > 0) {
                HapticFeedback.selectionClick();
                widget.onJumpToLine!(safeIdx - 1);
              }
            }
          : null,
      child: Column(
        children: [
          // Full-height clean Constellation Canvas (no distracting ghost lines)
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: LayoutBuilder(
                key: ValueKey('constellation_$safeIdx'),
                builder: (context, constraints) {
                  final size = Size(constraints.maxWidth, constraints.maxHeight);
                  final positions = _computeStarPositions(
                    nodes.length,
                    safeIdx + currentLine.text.hashCode,
                    size,
                  );

                  return AnimatedBuilder(
                    animation: _beamCtrl,
                    builder: (context, _) {
                      final clampedP = _beamCtrl.value.clamp(0.0, 1.0);
                      final activeWordFloat = nodes.length <= 1
                          ? 0.0
                          : clampedP * (nodes.length - 1);
                      final currentWordIdx = activeWordFloat.round().clamp(
                            0,
                            nodes.length - 1,
                          );

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: CustomPaint(
                              size: size,
                              painter: _ConstellationPainter(
                                points: positions,
                                progress: clampedP,
                                seed: safeIdx,
                                primaryColor: t.primary,
                                starColor: t.textPrimary,
                              ),
                            ),
                          ),
                          for (var i = 0; i < positions.length; i++)
                            _buildStarLabel(
                              t: t,
                              word: nodes[i],
                              pos: positions[i],
                              canvasSize: size,
                              index: i,
                              currentWordIdx: currentWordIdx,
                              isReached: i <= activeWordFloat + 0.15,
                              onTap: widget.isSynced &&
                                      widget.onJumpToLine != null
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      widget.onJumpToLine!(safeIdx);
                                    }
                                  : null,
                            ),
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
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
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
                  ? 'DESLIZA PARA CAMBIAR DE VERSO'
                  : 'AVANCE ESTIMADO • USA ≡ LISTA PARA VER COMPLETA',
              style: t.monoFont(TextStyle(
                fontSize: 9,
                letterSpacing: 1.4,
                color: t.textMuted.withValues(alpha: 0.5),
              )),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarLabel({
    required AppThemeTokens t,
    required String word,
    required Offset pos,
    required Size canvasSize,
    required int index,
    required int currentWordIdx,
    required bool isReached,
    VoidCallback? onTap,
  }) {
    final placeAbove = index.isEven;
    final isCurrent = index == currentWordIdx;
    const labelWidth = 112.0;
    final double left = (pos.dx - labelWidth / 2)
        .clamp(4.0, math.max(4.0, canvasSize.width - labelWidth - 4.0))
        .toDouble();
    final double top = (placeAbove ? (pos.dy - 34.0) : (pos.dy + 13.0))
        .clamp(4.0, math.max(4.0, canvasSize.height - 28.0))
        .toDouble();

    final textColor = isCurrent
        ? Colors.white
        : (isReached
            ? t.textPrimary.withValues(alpha: 0.85)
            : t.textPrimary.withValues(alpha: 0.32));

    return Positioned(
      left: left,
      top: top,
      width: labelWidth,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          scale: isCurrent ? 1.14 : 1.0,
          child: Text(
            word,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: isCurrent ? 15.5 : 13.0,
              fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
              color: textColor,
              height: 1.15,
              shadows: [
                Shadow(
                  color: isCurrent
                      ? t.primary.withValues(alpha: 0.88)
                      : Colors.black.withValues(alpha: 0.78),
                  blurRadius: isCurrent ? 13 : 7,
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  final List<Offset> points;
  final double progress;
  final int seed;
  final Color primaryColor;
  final Color starColor;

  const _ConstellationPainter({
    required this.points,
    required this.progress,
    required this.seed,
    required this.primaryColor,
    required this.starColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final nebulaRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final nebulaPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.78,
        colors: [
          primaryColor.withValues(alpha: 0.16),
          Colors.transparent,
        ],
      ).createShader(nebulaRect);
    canvas.drawRect(nebulaRect, nebulaPaint);

    final rng = math.Random(seed * 997 + 13);
    final dustPaint = Paint();
    for (var i = 0; i < 18; i++) {
      final sx = rng.nextDouble() * size.width;
      final sy = rng.nextDouble() * size.height;
      final r = 0.7 + rng.nextDouble() * 1.1;
      dustPaint.color =
          starColor.withValues(alpha: 0.12 + rng.nextDouble() * 0.2);
      canvas.drawCircle(Offset(sx, sy), r, dustPaint);
    }

    if (points.isEmpty) return;

    final segments = points.length - 1;
    final exactCursor = segments > 0 ? progress.clamp(0.0, 1.0) * segments : 0.0;

    if (segments > 0) {
      final fullPath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        fullPath.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(
        fullPath,
        Paint()
          ..color = starColor.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      final litPath = Path()..moveTo(points.first.dx, points.first.dy);
      final fullSegs = exactCursor.floor().clamp(0, segments);
      for (var i = 1; i <= fullSegs; i++) {
        litPath.lineTo(points[i].dx, points[i].dy);
      }
      Offset headPoint = points[fullSegs];
      if (fullSegs < segments) {
        final frac = exactCursor - fullSegs;
        headPoint = Offset.lerp(points[fullSegs], points[fullSegs + 1], frac)!;
        litPath.lineTo(headPoint.dx, headPoint.dy);
      }

      canvas.drawPath(
        litPath,
        Paint()
          ..color = primaryColor.withValues(alpha: 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      canvas.drawPath(
        litPath,
        Paint()
          ..color = starColor.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      canvas.drawCircle(
        headPoint,
        8.0,
        Paint()..color = primaryColor.withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        headPoint,
        3.2,
        Paint()..color = Colors.white,
      );
    }

    final activeIdx = exactCursor.round().clamp(0, points.length - 1);
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final isCurrent = i == activeIdx;
      final isReached = i <= exactCursor + 0.15;

      if (isCurrent) {
        canvas.drawCircle(
          pt,
          12.5,
          Paint()..color = primaryColor.withValues(alpha: 0.34),
        );
        canvas.drawCircle(
          pt,
          5.2,
          Paint()..color = primaryColor,
        );
        canvas.drawCircle(
          pt,
          2.6,
          Paint()..color = Colors.white,
        );
      } else if (isReached) {
        canvas.drawCircle(
          pt,
          8.0,
          Paint()..color = starColor.withValues(alpha: 0.22),
        );
        canvas.drawCircle(
          pt,
          3.4,
          Paint()..color = starColor,
        );
      } else {
        canvas.drawCircle(
          pt,
          2.4,
          Paint()..color = starColor.withValues(alpha: 0.28),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter old) {
    return (old.progress - progress).abs() > 0.004 ||
        old.seed != seed ||
        old.primaryColor != primaryColor ||
        old.starColor != starColor ||
        old.points.length != points.length;
  }
}
