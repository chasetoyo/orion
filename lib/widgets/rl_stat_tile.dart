import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// One cell of a statistics grid: an icon, a headline value, its label, and
/// an optional sub-label for a secondary figure — a delta against a previous
/// best, say.
class RlStatTile extends StatelessWidget {
  const RlStatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.subLabel,
    super.key,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? subLabel;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: palette.inkFaint),
          const SizedBox(height: AppSpacing.md),
          Text(
            value,
            style: AppTypography.numeric(size: 22, color: palette.ink),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: context.typography.labelMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              if (subLabel case final String subLabel) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  subLabel,
                  style: context.typography.labelMedium?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
