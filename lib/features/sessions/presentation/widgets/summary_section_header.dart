import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';

/// A section's title with its way in on the right, for the long summary page.
class SummarySectionHeader extends StatelessWidget {
  const SummarySectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: context.typography.titleLarge?.copyWith(
                fontSize: 22,
                letterSpacing: -0.4,
              ),
            ),
          ),
        ),
        RlPressable(
          onPressed: onAction,
          semanticLabel: '$title, $actionLabel',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  actionLabel,
                  style: context.typography.labelLarge?.copyWith(
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.accent),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
