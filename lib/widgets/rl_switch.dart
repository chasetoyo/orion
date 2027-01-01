import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// The app's on/off switch: a flat track and a pill that slides across it.
///
/// It doesn't handle taps. The row it sits in does, so a tap on the switch
/// gives the same tick and wash as a tap anywhere else on the row. Material's
/// switch claimed that tap for itself, and the row's feedback never ran.
///
/// It does follow a finger that slides it.
class RlSwitch extends StatefulWidget {
  const RlSwitch({required this.value, required this.onChanged, super.key});

  final bool value;

  /// Called when a slide ends on the other side.
  final ValueChanged<bool> onChanged;

  @override
  State<RlSwitch> createState() => _RlSwitchState();
}

class _RlSwitchState extends State<RlSwitch> {
  static const double _width = 50;
  static const double _height = 28;
  static const double _inset = AppSpacing.xs;
  static const double _thumbWidth = 24;
  static const double _travel = _width - _thumbWidth - _inset * 2;

  /// How much longer the thumb gets halfway across.
  static const double _stretch = 6;

  /// Where a finger has the thumb, from 0 (off) to 1 (on). Null when no finger
  /// is sliding it.
  double? _dragged;

  void _handleDragStart(DragStartDetails _) {
    setState(() => _dragged = widget.value ? 1 : 0);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final double from = _dragged ?? (widget.value ? 1 : 0);
    final double to = (from + details.delta.dx / _travel).clamp(0, 1);
    if ((from >= 0.5) != (to >= 0.5)) AppHaptics.selection();
    setState(() => _dragged = to);
  }

  void _handleDragEnd(DragEndDetails _) {
    final bool next = (_dragged ?? (widget.value ? 1 : 0)) >= 0.5;
    setState(() => _dragged = null);
    if (next != widget.value) widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool still =
        _dragged != null || MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _handleDragStart,
      onHorizontalDragUpdate: _handleDragUpdate,
      onHorizontalDragEnd: _handleDragEnd,
      onHorizontalDragCancel: () => setState(() => _dragged = null),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _dragged ?? (widget.value ? 1 : 0)),
        duration: still ? Duration.zero : AppDurations.quick,
        curve: AppCurves.standard,
        builder: (BuildContext context, double position, Widget? _) {
          final double stretch = _stretch * math.sin(math.pi * position);
          return Container(
            width: _width,
            height: _height,
            decoration: BoxDecoration(
              color: Color.lerp(
                palette.ink.withValues(alpha: 0.12),
                palette.accent,
                position,
              ),
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.pill),
              ),
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: _inset + _travel * position - stretch / 2,
                  top: _inset,
                  bottom: _inset,
                  width: _thumbWidth + stretch,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        palette.inkFaint,
                        palette.onAccent,
                        position,
                      ),
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.pill),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
