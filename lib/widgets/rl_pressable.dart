import 'package:flutter/material.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';

/// What a press feels like, physically. Named by intent so a call site says
/// what kind of thing was pressed rather than picking an intensity.
enum RlPressFeedback {
  /// No haptic. For presses that fire repeatedly or during a drag.
  none,

  /// The default: a light tick, for navigating and selecting.
  selection,

  /// A committed action — submit, confirm, destructive.
  action,
}

/// Press feedback primitive: a short, tight scale-down instead of a Material
/// ripple. Every tappable custom widget builds on this so touch response feels
/// the same everywhere.
///
/// The stages are deliberate: the scale and the haptic fire on *touch down*, so
/// the device answers the finger immediately, while [onPressed] runs on
/// release. That gap is most of why a native control feels responsive.
class RlPressable extends StatefulWidget {
  const RlPressable({
    required this.child,
    this.onPressed,
    this.onLongPress,
    this.scale = 0.97,
    this.feedback = RlPressFeedback.selection,
    this.highlight,
    this.highlightRadius = AppRadii.md,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  /// How far to shrink while held. Subtle by design.
  final double scale;

  final RlPressFeedback feedback;

  /// Optional wash painted behind the child while held — for large targets
  /// like list rows, where a 1% scale change alone is too quiet to register.
  final Color? highlight;

  final double highlightRadius;

  final String? semanticLabel;

  bool get isEnabled => onPressed != null || onLongPress != null;

  @override
  State<RlPressable> createState() => _RlPressableState();
}

class _RlPressableState extends State<RlPressable> {
  bool _held = false;

  void _setHeld(bool value) {
    if (_held == value || !widget.isEnabled) return;
    setState(() => _held = value);
  }

  void _handleTapDown(TapDownDetails _) {
    if (!widget.isEnabled) return;
    switch (widget.feedback) {
      case RlPressFeedback.none:
        break;
      case RlPressFeedback.selection:
        AppHaptics.selection();
      case RlPressFeedback.action:
        AppHaptics.action();
    }
    _setHeld(true);
  }

  @override
  Widget build(BuildContext context) {
    final Color? highlight = widget.highlight;

    Widget content = widget.child;
    if (highlight != null) {
      content = AnimatedContainer(
        duration: AppDurations.instant,
        curve: AppCurves.standard,
        decoration: BoxDecoration(
          color: _held ? highlight : Colors.transparent,
          borderRadius: BorderRadius.all(
            Radius.circular(widget.highlightRadius),
          ),
        ),
        child: content,
      );
    }

    return Semantics(
      button: true,
      enabled: widget.isEnabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _handleTapDown,
        onTapUp: (TapUpDetails _) => _setHeld(false),
        onTapCancel: () => _setHeld(false),
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _held ? widget.scale : 1,
          duration: AppDurations.instant,
          // Overshoot on release only: held, it should track the finger
          // directly; released, the small bounce is what sells the control as
          // a physical thing.
          curve: _held ? AppCurves.standard : AppCurves.settle,
          child: AnimatedOpacity(
            opacity: widget.isEnabled ? 1 : 0.45,
            duration: AppDurations.quick,
            curve: AppCurves.standard,
            child: content,
          ),
        ),
      ),
    );
  }
}
