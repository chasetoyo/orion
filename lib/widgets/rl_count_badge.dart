import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// How many of something are waiting, at the end of the row that leads to them.
class RlCountBadge extends StatelessWidget {
  const RlCountBadge({required this.count, super.key});

  static const double _size = 22;

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      constraints: const BoxConstraints(minWidth: _size, minHeight: _size),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs + AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: palette.accent,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '$count',
          style: AppTypography.numeric(size: 12, color: palette.onAccent),
        ),
      ),
    );
  }
}
