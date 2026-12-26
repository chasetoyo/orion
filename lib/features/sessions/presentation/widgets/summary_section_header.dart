import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';

/// A section's title, with its way in on the right when it has one.
class SummarySectionHeader extends StatelessWidget {
  const SummarySectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? actionLabel = this.actionLabel;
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
        if (actionLabel != null)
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
                  RlGlyph(
                    RlGlyphs.chevronRight,
                    size: 16,
                    color: palette.accent,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
