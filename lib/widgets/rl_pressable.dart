import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';

/// Press feedback primitive: a short, tight scale-down instead of a Material
/// ripple. Every tappable custom widget builds on this so touch response feels
/// the same everywhere.
class RlPressable extends StatefulWidget {
  const RlPressable({
    required this.child,
    this.onPressed,
    this.scale = 0.97,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;

  /// How far to shrink while held. Subtle by design.
  final double scale;

  final String? semanticLabel;

  bool get isEnabled => onPressed != null;

  @override
  State<RlPressable> createState() => _RlPressableState();
}

class _RlPressableState extends State<RlPressable> {
  bool _held = false;

  void _setHeld(bool value) {
    if (_held == value || !widget.isEnabled) return;
    setState(() => _held = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.isEnabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (TapDownDetails _) => _setHeld(true),
        onTapUp: (TapUpDetails _) => _setHeld(false),
        onTapCancel: () => _setHeld(false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _held ? widget.scale : 1,
          duration: AppDurations.instant,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: widget.isEnabled ? 1 : 0.45,
            duration: AppDurations.quick,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
