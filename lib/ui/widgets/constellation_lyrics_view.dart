import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/track_item.dart';
import '../../theme/app_themes.dart';

/// Interactive Constellation Lyrics canvas.
/// Renders the active verse as connected glowing star-words, with subtle
/// ghost previews of the previous and next verses.
/// Zero continuous animation loops — repaints only when [activeIdx] changes.
class ConstellationLyricsView extends StatelessWidget {
  final AppThemeTokens tokens;
  final List<LyricLine> lines;
  final int activeIdx;
  final bool isSynced;
  final bool showTranslation;
  final ValueChanged<int>? onJumpToLine;

  const ConstellationLyricsView({
    super.key,
    required this.tokens,
    required this.lines,
    required this.activeIdx,
    required this.isSynced,
    required this.showTranslation,
    this.onJumpToLine,
  });

  List<String> _splitIntoStarNodes(String text) {
    final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return const ['♪'];
    final raw = cleaned.split(' ');
    if (raw.length <= 6) return raw;

    // Group short adjacent words so the constellation stays airy (max 6 stars)
    final grouped = <String>[];
    final targetGroups = 6;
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
      final x = (padX + usableW * frac + jitterX).clamp(padX, size.width - padX);
      final wave = math.sin(frac * math.pi * 1.65 + phase);
      final zigzag = (i.isEven ? -1.0 : 1.0) * 0.35;
      final y = (centerY + (wave * 0.65 + zigzag) * amplitude)
          .clamp(size.height * 0.22, size.height * 0.78);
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

    final safeIdx = (isSynced && activeIdx >= 0 && activeIdx < lines.length)
        ? activeIdx
        : 0;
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
                            color: t.textMuted.withValues(alpha: 0.48),
                          )),
                        ),
                      ),
                    ),
                  ),
          ),

          // Main Constellation Canvas
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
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

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Starfield + Constellation lines + Star dots
                      RepaintBoundary(
                        child: CustomPaint(
                          size: size,
                          painter: _ConstellationPainter(
                            points: positions,
                            seed: safeIdx,
                            primaryColor: t.primary,
                            starColor: t.textPrimary,
                          ),
                        ),
                      ),

                      // Word labels positioned cleanly above/below each star
                      for (var i = 0; i < positions.length; i++)
                        _buildStarLabel(
                          context: context,
                          t: t,
                          word: nodes[i],
                          pos: positions[i],
                          canvasSize: size,
                          index: i,
                          total: positions.length,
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
                  : 'SIN TIMESTAMPS • CAMBIA A LISTA PARA LEER COMPLETA',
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
    required BuildContext context,
    required AppThemeTokens t,
    required String word,
    required Offset pos,
    required Size canvasSize,
    required int index,
    required int total,
    VoidCallback? onTap,
  }) {
    final placeAbove = index.isEven;
    final isAnchor = index == 0 || index == total ~/ 2;
    const labelWidth = 104.0;
    final double left = (pos.dx - labelWidth / 2)
        .clamp(4.0, math.max(4.0, canvasSize.width - labelWidth - 4.0))
        .toDouble();
    final double top = (placeAbove ? (pos.dy - 30.0) : (pos.dy + 11.0))
        .clamp(4.0, math.max(4.0, canvasSize.height - 28.0))
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      width: labelWidth,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          word,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: isAnchor ? 14.5 : 13.0,
            fontWeight: isAnchor ? FontWeight.w800 : FontWeight.w600,
            color: isAnchor
                ? t.textPrimary
                : t.textPrimary.withValues(alpha: 0.85),
            height: 1.15,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.78),
                blurRadius: 8,
              ),
            ],
          )),
        ),
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  final List<Offset> points;
  final int seed;
  final Color primaryColor;
  final Color starColor;

  const _ConstellationPainter({
    required this.points,
    required this.seed,
    required this.primaryColor,
    required this.starColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle radial nebula aura behind the constellation (zero blur filter)
    final nebulaRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final nebulaPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.75,
        colors: [
          primaryColor.withValues(alpha: 0.14),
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
      dustPaint.color = starColor.withValues(alpha: 0.12 + rng.nextDouble() * 0.2);
      canvas.drawCircle(Offset(sx, sy), r, dustPaint);
    }

    if (points.isEmpty) return;

    // 3. Connected constellation polyline
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }

      // Faint outer glow stroke
      canvas.drawPath(
        path,
        Paint()
          ..color = primaryColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Crisp inner star-thread
      canvas.drawPath(
        path,
        Paint()
          ..color = starColor.withValues(alpha: 0.48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // 4. Star nodes with halos
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final isAccentStar = i == 0 || i == points.length - 1;
      final dotColor = isAccentStar ? primaryColor : starColor;
      final radius = i == points.length ~/ 2 ? 4.2 : 3.2;

      canvas.drawCircle(
        pt,
        radius * 2.6,
        Paint()..color = dotColor.withValues(alpha: 0.20),
      );
      canvas.drawCircle(
        pt,
        radius,
        Paint()..color = dotColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter old) {
    return old.seed != seed ||
        old.primaryColor != primaryColor ||
        old.starColor != starColor ||
        old.points.length != points.length;
  }
}
