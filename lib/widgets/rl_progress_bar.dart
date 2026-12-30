import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// How far along a piece of work with a known end is.
///
/// For work that can't say, use `RlActivityDots`.
class RlProgressBar extends StatelessWidget {
  const RlProgressBar({required this.value, super.key});

  /// 0 to 1.
  final double value;

  static const double _height = 6;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      child: ColoredBox(
        color: palette.hairline,
        child: SizedBox(
          height: _height,
          width: double.infinity,
          child: AnimatedFractionallySizedBox(
            duration: AppDurations.quick,
            alignment: AlignmentDirectional.centerStart,
            widthFactor: value.clamp(0, 1),
            child: ColoredBox(color: palette.accent),
          ),
        ),
      ),
    );
  }
}
