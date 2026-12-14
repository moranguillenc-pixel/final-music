import 'package:flutter/material.dart';

/// Provides desktop hover feedback and tactile press micro-scaling (0.97)
/// without rebuilding parent subtrees.
class TactileInteractive extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final Duration? duration;
  final Curve? curve;
  final Widget Function(BuildContext context, bool pressed, bool hovered) builder;

  const TactileInteractive({
    super.key,
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.duration,
    this.curve,
  });

  @override
  State<TactileInteractive> createState() => _TactileInteractiveState();
}

class _TactileInteractiveState extends State<TactileInteractive> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.onTap != null
            ? (_) {
                setState(() => _pressed = false);
                widget.onTap?.call();
              }
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        onLongPress: widget.onLongPress != null
            ? () {
                setState(() => _pressed = false);
                widget.onLongPress?.call();
              }
            : null,
        child: AnimatedScale(
          scale: (_pressed && !reduceMotion) ? widget.pressedScale : 1.0,
          duration: reduceMotion
              ? Duration.zero
              : (widget.duration ?? const Duration(milliseconds: 110)),
          curve: widget.curve ?? Curves.easeOutCubic,
          child: widget.builder(context, _pressed, _hovered),
        ),
      ),
    );
  }
}
