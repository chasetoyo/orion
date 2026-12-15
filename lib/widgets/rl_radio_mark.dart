import 'package:material_ui/material_ui.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// The selected/unselected mark for a one-of-many row.
///
/// Painted rather than assembled from Material's [Radio], which brings its own
/// 48pt tap target, splash and colour scheme — none of which belong inside an
/// [RlListRow] that already owns the gesture. This is a mark, not a control:
/// it reports state and never handles a tap itself.
class RlRadioMark extends StatelessWidget {
  const RlRadioMark({required this.selected, super.key});

  final bool selected;

  static const double _diameter = 20;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color color = selected ? palette.accent : palette.hairline;

    return AnimatedContainer(
      duration: AppDurations.quick,
      curve: AppCurves.standard,
      width: _diameter,
      height: _diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: selected ? 2 : 1.5),
      ),
      child: AnimatedScale(
        duration: AppDurations.quick,
        // The dot lands with a small overshoot, so picking an option reads as
        // a thing snapping into place rather than a colour swap.
        curve: AppCurves.settle,
        scale: selected ? 1 : 0,
        child: Container(
          width: AppSpacing.sm + AppSpacing.xxs,
          height: AppSpacing.sm + AppSpacing.xxs,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.accent,
          ),
        ),
      ),
    );
  }
}
