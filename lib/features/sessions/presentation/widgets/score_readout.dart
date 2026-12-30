import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

/// What the chart below has selected: its name, its figure, and at the far
/// edge how that compares.
class ScoreReadout extends StatelessWidget {
  const ScoreReadout({
    required this.label,
    required this.value,
    this.aside,
    this.asideColor,
    super.key,
  });

  final String label;
  final String value;
  final String? aside;

  /// Defaults to the ink.
  final Color? asideColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(label, style: scoreLabelStyle(context)),
            const SizedBox(height: AppSpacing.xs),
            // The comparison drops under the figure when large text leaves no
            // room beside it.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppSpacing.md,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: AppTypography.numeric(
                      size: 34,
                      color: palette.ink,
                    ).copyWith(letterSpacing: -1.2),
                  ),
                ),
                if (aside case final String aside)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      aside,
                      style: AppTypography.numeric(
                        size: 20,
                        color: asideColor ?? palette.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The quiet name over a figure, wherever one appears on the score pages.
TextStyle? scoreLabelStyle(BuildContext context) => context
    .typography
    .labelMedium
    ?.copyWith(fontWeight: FontWeight.w500, height: 1.35);
