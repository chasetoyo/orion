import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

/// A headline figure: the number large, its unit and any words after it set
/// smaller on the same baseline.
class LargeFigure extends StatelessWidget {
  const LargeFigure({required this.value, this.unit, this.suffix, super.key});

  final String value;
  final String? unit;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            value,
            style: AppTypography.numeric(
              size: 40,
              color: palette.ink,
            ).copyWith(letterSpacing: -1.2),
          ),
          if (unit != null) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            Text(
              unit!,
              style: context.typography.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                color: palette.ink,
              ),
            ),
          ],
          if (suffix != null) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            Text(
              suffix!,
              style: context.typography.bodyMedium?.copyWith(
                fontSize: 14,
                color: palette.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
