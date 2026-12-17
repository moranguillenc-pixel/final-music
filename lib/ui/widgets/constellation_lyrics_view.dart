import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/track_item.dart';
import '../../theme/app_themes.dart';

/// Interactive Constellation Lyrics canvas.
/// Progressively illuminates the active verse star-by-star along connected
/// constellation lines following [verseProgressNotifier] (0.0 -> 1.0).
/// Strictly driven by playback position — zero idle animation loops when paused.
class ConstellationLyricsView extends StatelessWidget {
  final AppThemeTokens tokens;
  final List<LyricLine> lines;
  final int activeIdx;
  final bool isSynced;
  final bool showTranslation;
  final ValueListenable<double> verseProgressNotifier;
  final ValueChanged<int>? onJumpToLine;

  const ConstellationLyricsView({
    super.key,
    required this.tokens,
    required this.lines,
    required this.activeIdx,
    required this.isSynced,
    required this.showTranslation,
    required this.verseProgressNotifier,
    this.onJumpToLine,
  });

  List<String> _splitIntoStarNodes(String text) {
    final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return const ['♪'];
    final raw = cleaned.split(' ');
    if (raw.length <= 6) return raw;

    // Group adjacent words so the constellation stays airy (max 6 stars)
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
    final t = tokens;
    if (lines.isEmpty) {
      return Center(
        child: Text(
          'Sin letras disponibles para esta pista',
          style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
        ),
      );
    }

    final safeIdx = (activeIdx >= 0 && activeIdx < lines.length) ? activeIdx : 0;
    final currentLine = lines[safeIdx];
    final prevLine = safeIdx > 0 ? lines[safeIdx - 1] : null;
    final nextLine = safeIdx + 1 < lines.length ? lines[safeIdx + 1] : null;
    final nodes = _splitIntoStarNodes(currentLine.text);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: isSynced && onJumpToLine != null
          ? (details) {
              final vx = details.primaryVelocity ?? 0;
              if (vx < -220 && safeIdx + 1 < lines.length) {
                HapticFeedback.selectionClick();
                onJumpToLine!(safeIdx + 1);
              } else if (vx > 220 && safeIdx > 0) {
                HapticFeedback.selectionClick();
                onJumpToLine!(safeIdx - 1);
              }
            }
          : null,
      child: Column(
        children: [
          // Previous verse ghost (tap to jump back)
          SizedBox(
            height: 36,
            child: prevLine == null
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: isSynced && onJumpToLine != null
                        ? () {
                            HapticFeedback.selectionClick();
                            onJumpToLine!(safeIdx - 1);
                          }
                        : null,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Text(
                          prevLine.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: t.bodyFont(TextStyle(
                            fontSize: 12.5,
                            color: t.textMuted.withValues(alpha: 0.45),
                          )),
                        ),
                      ),
                    ),
                  ),
          ),

          // Main Constellation Canvas (progressively illuminates star-by-star)
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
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

                  return ValueListenableBuilder<double>(
                    valueListenable: verseProgressNotifier,
                    builder: (context, progress, _) {
                      final clampedP = progress.clamp(0.0, 1.0);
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
                          // Starfield + progressive constellation beam + lit stars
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

                          // Word labels that light up as the beam reaches each star
                          for (var i = 0; i < positions.length; i++)
                            _buildStarLabel(
                              t: t,
                              word: nodes[i],
                              pos: positions[i],
                              canvasSize: size,
                              index: i,
                              currentWordIdx: currentWordIdx,
                              isReached: i <= activeWordFloat + 0.15,
                              onTap: isSynced && onJumpToLine != null
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      onJumpToLine!(safeIdx);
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
          if (showTranslation &&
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
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: t.secondary.withValues(alpha: 0.9),
                )),
              ),
            ),

          // Next verse preview (tap to jump forward)
          SizedBox(
            height: 38,
            child: nextLine == null
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: isSynced && onJumpToLine != null
                        ? () {
                            HapticFeedback.selectionClick();
                            onJumpToLine!(safeIdx + 1);
                          }
                        : null,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Text(
                          nextLine.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: t.bodyFont(TextStyle(
                            fontSize: 13,
                            color: t.textPrimary.withValues(alpha: 0.45),
                          )),
                        ),
                      ),
                    ),
                  ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              isSynced
                  ? 'DESLIZA O TOCA UN VERSO PARA SALTAR'
                  : 'AVANCE ESTIMADO • USA ≡ LISTA PARA VER COMPLETA',
              style: t.monoFont(TextStyle(
                fontSize: 9,
                letterSpacing: 1.4,
                color: t.textMuted.withValues(alpha: 0.55),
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
    const labelWidth = 108.0;
    final double left = (pos.dx - labelWidth / 2)
        .clamp(4.0, math.max(4.0, canvasSize.width - labelWidth - 4.0))
        .toDouble();
    final double top = (placeAbove ? (pos.dy - 32.0) : (pos.dy + 12.0))
        .clamp(4.0, math.max(4.0, canvasSize.height - 28.0))
        .toDouble();

    final textColor = isCurrent
        ? Colors.white
        : (isReached
            ? t.textPrimary.withValues(alpha: 0.82)
            : t.textPrimary.withValues(alpha: 0.34));

    return Positioned(
      left: left,
      top: top,
      width: labelWidth,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          scale: isCurrent ? 1.12 : 1.0,
          child: Text(
            word,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: isCurrent ? 15.0 : 13.0,
              fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
              color: textColor,
              height: 1.15,
              shadows: [
                Shadow(
                  color: isCurrent
                      ? t.primary.withValues(alpha: 0.85)
                      : Colors.black.withValues(alpha: 0.78),
                  blurRadius: isCurrent ? 12 : 7,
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
    // 1. Subtle radial nebula aura behind the constellation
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

    // 2. Ambient background dust stars (deterministic)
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

    // 3. Dim guide constellation polyline (full verse outline)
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

      // 4. Progressive illuminated path up to exactCursor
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

      // Outer glowing beam
      canvas.drawPath(
        litPath,
        Paint()
          ..color = primaryColor.withValues(alpha: 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Bright inner thread
      canvas.drawPath(
        litPath,
        Paint()
          ..color = starColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Travelling comet spark at headPoint
      canvas.drawCircle(
        headPoint,
        7.5,
        Paint()..color = primaryColor.withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        headPoint,
        3.0,
        Paint()..color = Colors.white,
      );
    }

    // 5. Star nodes (upcoming = dim, reached = lit, active = blazing)
    final activeIdx = exactCursor.round().clamp(0, points.length - 1);
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final isCurrent = i == activeIdx;
      final isReached = i <= exactCursor + 0.15;

      if (isCurrent) {
        canvas.drawCircle(
          pt,
          12.0,
          Paint()..color = primaryColor.withValues(alpha: 0.32),
        );
        canvas.drawCircle(
          pt,
          5.0,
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
    return (old.progress - progress).abs() > 0.008 ||
        old.seed != seed ||
        old.primaryColor != primaryColor ||
        old.starColor != starColor ||
        old.points.length != points.length;
  }
}
