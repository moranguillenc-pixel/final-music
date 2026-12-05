import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_themes.dart';

class ChamferClipper extends CustomClipper<Path> {
  final double cut;

  const ChamferClipper({this.cut = 14});

  @override
  Path getClip(Size size) {
    final c = cut.clamp(0.0, size.shortestSide / 3);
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
  bool shouldReclip(ChamferClipper oldClipper) => oldClipper.cut != cut;
}

Widget wrapThemeShape(AppThemeTokens t, {required Widget child, double cut = 14}) {
  if (t.archetype == ThemeArchetype.tacticalHud) {
    return ClipPath(clipper: ChamferClipper(cut: cut), child: child);
  }
  if (t.archetype == ThemeArchetype.atmosphericMinimal) {
    return ClipRRect(borderRadius: BorderRadius.circular(24), child: child);
  }
  return child;
}

ShapeBorder themedButtonShape(AppThemeTokens t, {double cut = 10}) {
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
