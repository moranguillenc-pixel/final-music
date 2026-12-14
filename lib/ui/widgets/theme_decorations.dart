import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_themes.dart';

// ---------------------------------------------------------------------------
// Reusable CustomClippers for ThemeShape
// ---------------------------------------------------------------------------

/// Angular Batcomputer HUD chamfered corners (cut top-right & bottom-left, or all 4).
class ChamferClipper extends CustomClipper<Path> {
  final double cut;
  final bool allCorners;

  const ChamferClipper({this.cut = 14, this.allCorners = false});

  @override
  Path getClip(Size size) {
    final c = cut.clamp(0.0, size.shortestSide / 3);
    if (allCorners) {
      return Path()
        ..moveTo(c, 0)
        ..lineTo(size.width - c, 0)
        ..lineTo(size.width, c)
        ..lineTo(size.width, size.height - c)
        ..lineTo(size.width - c, size.height)
        ..lineTo(c, size.height)
        ..lineTo(0, size.height - c)
        ..lineTo(0, c)
        ..close();
    }
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width - c, 0)
      ..lineTo(size.width, c)
      ..lineTo(size.width, size.height)
      ..lineTo(c, size.height)
      ..lineTo(0, size.height - c)
      ..close();
  }

  @override
  bool shouldReclip(ChamferClipper oldClipper) =>
      oldClipper.cut != cut || oldClipper.allCorners != allCorners;
}

/// Arched top silhouette (imperial/editorial).
class ArchClipper extends CustomClipper<Path> {
  final double bottomRadius;

  const ArchClipper({this.bottomRadius = 10});

  @override
  Path getClip(Size size) {
    final r = bottomRadius.clamp(0.0, size.shortestSide / 3);
    final archH = math.min(size.width * 0.42, size.height * 0.45);
    return Path()
      ..moveTo(0, archH)
      ..quadraticBezierTo(size.width / 2, -archH * 0.35, size.width, archH)
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(size.width, size.height, size.width - r, size.height)
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..close();
  }

  @override
  bool shouldReclip(ArchClipper oldClipper) =>
      oldClipper.bottomRadius != bottomRadius;
}

/// Organic soft blob/petal silhouette.
class BlobClipper extends CustomClipper<Path> {
  const BlobClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(w * 0.14, 0)
      ..quadraticBezierTo(w * 0.62, -h * 0.04, w * 0.94, h * 0.14)
      ..quadraticBezierTo(w * 1.04, h * 0.54, w * 0.88, h * 0.92)
      ..quadraticBezierTo(w * 0.44, h * 1.04, w * 0.08, h * 0.86)
      ..quadraticBezierTo(-w * 0.04, h * 0.44, w * 0.14, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant BlobClipper oldClipper) => false;
}

/// Tactical notched / torn mechanical frame (R6 breach plate).
class TornEdgeClipper extends CustomClipper<Path> {
  final double notch;

  const TornEdgeClipper({this.notch = 8});

  @override
  Path getClip(Size size) {
    final n = notch.clamp(0.0, size.shortestSide / 5);
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(0, n)
      ..lineTo(n, 0)
      ..lineTo(w * 0.68, 0)
      ..lineTo(w * 0.72, n * 0.5)
      ..lineTo(w - n, n * 0.5)
      ..lineTo(w, n * 1.5)
      ..lineTo(w, h - n)
      ..lineTo(w - n, h)
      ..lineTo(w * 0.28, h)
      ..lineTo(w * 0.24, h - n * 0.5)
      ..lineTo(0, h - n * 0.5)
      ..close();
  }

  @override
  bool shouldReclip(TornEdgeClipper oldClipper) => oldClipper.notch != notch;
}

/// Kinetic skewed parallelogram cut (Nightwing acrobatic momentum).
class SkewedCutClipper extends CustomClipper<Path> {
  final double slant;

  const SkewedCutClipper({this.slant = 14});

  @override
  Path getClip(Size size) {
    final s = slant.clamp(0.0, size.width * 0.18);
    return Path()
      ..moveTo(s, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width - s, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(SkewedCutClipper oldClipper) => oldClipper.slant != slant;
}

/// 35mm filmstrip silhouette with subtle side notches.
class FilmstripClipper extends CustomClipper<Path> {
  const FilmstripClipper();

  @override
  Path getClip(Size size) {
    return Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
  }

  @override
  bool shouldReclip(covariant FilmstripClipper oldClipper) => false;
}

// ---------------------------------------------------------------------------
// Reusable ShapeBorders matching ThemeShape
// ---------------------------------------------------------------------------

/// Custom ShapeBorder that draws an angular two-corner chamfer (Batman HUD).
class DiagonalChamferBorder extends OutlinedBorder {
  final double cut;

  const DiagonalChamferBorder({
    this.cut = 12,
    super.side = BorderSide.none,
  });

  Path _path(Rect rect) {
    final c = cut.clamp(0.0, rect.shortestSide / 3);
    return Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.right - c, rect.top)
      ..lineTo(rect.right, rect.top + c)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.left + c, rect.bottom)
      ..lineTo(rect.left, rect.bottom - c)
      ..close();
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) =>
      DiagonalChamferBorder(cut: cut, side: side ?? this.side);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side == BorderSide.none || side.width <= 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) =>
      DiagonalChamferBorder(cut: cut * t, side: side.scale(t));
}

/// Custom ShapeBorder that draws a skewed parallelogram (Nightwing kinetic).
class SkewedSlantBorder extends OutlinedBorder {
  final double slant;

  const SkewedSlantBorder({
    this.slant = 12,
    super.side = BorderSide.none,
  });

  Path _path(Rect rect) {
    final s = slant.clamp(0.0, rect.width * 0.16);
    return Path()
      ..moveTo(rect.left + s, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right - s, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) =>
      SkewedSlantBorder(slant: slant, side: side ?? this.side);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side == BorderSide.none || side.width <= 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) =>
      SkewedSlantBorder(slant: slant * t, side: side.scale(t));
}

/// Custom ShapeBorder for tactical notched R6 plates.
class TacticalNotchBorder extends OutlinedBorder {
  final double notch;

  const TacticalNotchBorder({
    this.notch = 7,
    super.side = BorderSide.none,
  });

  Path _path(Rect rect) {
    final n = notch.clamp(0.0, rect.shortestSide / 4);
    return Path()
      ..moveTo(rect.left, rect.top + n)
      ..lineTo(rect.left + n, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.bottom - n)
      ..lineTo(rect.right - n, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) =>
      TacticalNotchBorder(notch: notch, side: side ?? this.side);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side == BorderSide.none || side.width <= 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) =>
      TacticalNotchBorder(notch: notch * t, side: side.scale(t));
}

// ---------------------------------------------------------------------------
// Theme-aware Shape helpers
// ---------------------------------------------------------------------------

OutlinedBorder themedShapeBorder(
  AppThemeTokens t, {
  double cut = 12,
  BorderSide side = BorderSide.none,
}) {
  return switch (t.shape) {
    ThemeShape.chamfer => DiagonalChamferBorder(cut: cut, side: side),
    ThemeShape.torn => TacticalNotchBorder(notch: cut * 0.65, side: side),
    ThemeShape.skewed => SkewedSlantBorder(slant: cut * 0.85, side: side),
    ThemeShape.arch => RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(cut * 2.2),
          bottom: Radius.circular(t.cardRadius),
        ),
        side: side,
      ),
    ThemeShape.blob => RoundedRectangleBorder(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(26),
          topRight: Radius.circular(10),
          bottomRight: Radius.circular(26),
          bottomLeft: Radius.circular(10),
        ),
        side: side,
      ),
    ThemeShape.comic => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: side == BorderSide.none
            ? BorderSide(color: t.border, width: 2)
            : side,
      ),
    ThemeShape.filmstrip => RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: side,
      ),
    ThemeShape.rounded => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.cardRadius),
        side: side,
      ),
  };
}

Widget wrapThemeShape(
  AppThemeTokens t, {
  required Widget child,
  double cut = 14,
}) {
  switch (t.shape) {
    case ThemeShape.chamfer:
      return ClipPath(clipper: ChamferClipper(cut: cut), child: child);
    case ThemeShape.torn:
      return ClipPath(clipper: TornEdgeClipper(notch: cut * 0.55), child: child);
    case ThemeShape.skewed:
      return ClipPath(clipper: SkewedCutClipper(slant: cut * 0.8), child: child);
    case ThemeShape.arch:
      return ClipPath(clipper: const ArchClipper(), child: child);
    case ThemeShape.blob:
      return ClipPath(clipper: const BlobClipper(), child: child);
    case ThemeShape.filmstrip:
      return ClipPath(clipper: const FilmstripClipper(), child: child);
    case ThemeShape.comic:
      return ClipRRect(borderRadius: BorderRadius.circular(4), child: child);
    case ThemeShape.rounded:
      if (t.archetype == ThemeArchetype.atmosphericMinimal) {
        return ClipRRect(borderRadius: BorderRadius.circular(24), child: child);
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(t.cardRadius),
        child: child,
      );
  }
}

/// Reusable shaped container that paints background + border along the exact
/// [ThemeShape] path (chamfer, torn, skewed, etc.) while keeping `ThemeShape.rounded`
/// identical to standard `BoxDecoration`.
class ThemedShapeContainer extends StatelessWidget {
  final AppThemeTokens tokens;
  final Widget child;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final double cut;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final List<BoxShadow>? shadows;

  const ThemedShapeContainer({
    super.key,
    required this.tokens,
    required this.child,
    this.color,
    this.borderColor,
    this.borderWidth = 1.0,
    this.cut = 12,
    this.padding,
    this.margin,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    final shape = themedShapeBorder(
      tokens,
      cut: cut,
      side: BorderSide(
        color: borderColor ?? tokens.border,
        width: borderWidth,
      ),
    );
    return Container(
      margin: margin,
      padding: padding,
      decoration: ShapeDecoration(
        color: color ?? tokens.surface,
        shape: shape,
        shadows: shadows,
      ),
      child: child,
    );
  }
}

OutlinedBorder themedButtonShape(AppThemeTokens t, {double cut = 10}) {
  if (t.shape != ThemeShape.rounded) {
    return themedShapeBorder(
      t,
      cut: cut,
      side: t.shape == ThemeShape.comic
          ? BorderSide(color: t.border, width: 2)
          : BorderSide.none,
    );
  }
  switch (t.archetype) {
    case ThemeArchetype.tacticalHud:
      return BeveledRectangleBorder(borderRadius: BorderRadius.circular(cut));
    case ThemeArchetype.atmosphericMinimal:
      return const StadiumBorder();
    case ThemeArchetype.comicPanel:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: t.border, width: 2),
      );
    case ThemeArchetype.analogField:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: t.border, width: 1.2),
      );
    case ThemeArchetype.editorialNoir:
    case ThemeArchetype.energyAura:
    case ThemeArchetype.glass:
    case ThemeArchetype.swiss:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.cardRadius));
  }
}

BoxDecoration themedCardDecoration(
  AppThemeTokens t, {
  Color? color,
  bool highlighted = false,
  bool pressed = false,
  bool hovered = false,
}) {
  final activeBorder = highlighted || hovered ? t.primary : t.border;
  switch (t.archetype) {
    case ThemeArchetype.comicPanel:
      return BoxDecoration(
        color: color ?? t.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: activeBorder, width: 2),
        boxShadow: [
          BoxShadow(
            color: highlighted ? t.primary : t.primary.withValues(alpha: 0.9),
            offset: pressed ? Offset.zero : const Offset(4, 4),
            blurRadius: 0,
          ),
        ],
      );
    case ThemeArchetype.swiss:
      return BoxDecoration(
        color: hovered ? t.surface.withValues(alpha: 0.45) : Colors.transparent,
        border: Border(bottom: BorderSide(color: activeBorder)),
      );
    case ThemeArchetype.editorialNoir:
      return BoxDecoration(
        color: hovered ? t.surfaceLow : Colors.transparent,
        border: Border(bottom: BorderSide(color: activeBorder, width: 0.5)),
      );
    case ThemeArchetype.energyAura:
      return BoxDecoration(
        color: color ?? t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: activeBorder, width: highlighted || hovered ? 1.5 : 1),
        boxShadow: [
          BoxShadow(
            color: t.primary.withValues(alpha: highlighted || hovered ? 0.34 : 0.16),
            blurRadius: highlighted || hovered ? 24 : 14,
            spreadRadius: highlighted ? 1 : 0,
          ),
        ],
      );
    case ThemeArchetype.tacticalHud:
      return BoxDecoration(
        color: hovered ? t.surfaceHigh : (color ?? t.surface),
        border: Border(
          left: BorderSide(color: highlighted || hovered ? t.primary : t.border, width: 3),
          top: BorderSide(color: activeBorder),
          right: BorderSide(color: activeBorder),
          bottom: BorderSide(color: activeBorder),
        ),
      );
    case ThemeArchetype.atmosphericMinimal:
      return BoxDecoration(
        color: (color ?? t.surface).withValues(alpha: hovered ? 0.85 : 0.70),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: activeBorder.withValues(alpha: hovered ? 0.8 : 0.45)),
      );
    case ThemeArchetype.analogField:
      return BoxDecoration(
        color: hovered ? t.surfaceHigh : (color ?? t.surface),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: activeBorder, width: 1.2),
      );
    case ThemeArchetype.glass:
      return BoxDecoration(
        color: hovered ? t.surfaceHigh : (color ?? t.surface),
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: activeBorder),
      );
  }
}

/// Wraps [child] in a subtle translucent blur for [ThemeArchetype.atmosphericMinimal]
/// or a double hairline frame for [ThemeArchetype.analogField].
Widget wrapArchetypeSurface(
  AppThemeTokens t, {
  required Widget child,
  bool hovered = false,
}) {
  if (t.archetype == ThemeArchetype.atmosphericMinimal) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: child,
      ),
    );
  }
  if (t.archetype == ThemeArchetype.analogField) {
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (hovered ? t.primary : t.border).withValues(alpha: 0.65),
          width: 0.8,
        ),
      ),
      child: child,
    );
  }
  return child;
}
