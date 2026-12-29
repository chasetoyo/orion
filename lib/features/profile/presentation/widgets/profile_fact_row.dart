import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';

/// One figure in a card, under a hairline, that opens what it came from.
class ProfileFactRow extends StatelessWidget {
  const ProfileFactRow({
    required this.glyph,
    required this.label,
    required this.value,
    required this.onTap,
    this.detail,
    this.chart,
    super.key,
  });

  final RlGlyphs glyph;
  final String label;
  final String value;
  final VoidCallback onTap;

  /// A quieter second line — where the figure was set.
  final String? detail;

  /// Drawn between the label and the value.
  final Widget? chart;

  /// Whether the driver's text size leaves no room for a drawing beside the
  /// words. The words win.
  static bool isLargeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) > 20;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      highlightRadius: 0,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            RlGlyph(glyph, size: 20, color: palette.accent),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: context.typography.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: context.typography.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            if (chart != null && !isLargeText(context)) ...<Widget>[
              chart!,
              const SizedBox(width: AppSpacing.md),
            ],
            Text(
              value,
              style: AppTypography.numeric(
                size: 16,
                color: palette.ink,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const ProfileChevron(),
          ],
        ),
      ),
    );
  }
}

/// The mark on everything here that opens another screen.
class ProfileChevron extends StatelessWidget {
  const ProfileChevron({super.key});

  @override
  Widget build(BuildContext context) =>
      RlGlyph(RlGlyphs.chevronRight, size: 16, color: context.palette.inkMuted);
}
