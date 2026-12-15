import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// A labelled switch.
///
/// Material's [SwitchListTile] is a [ListTile], which this codebase does not
/// use in feature code. The whole row is the target rather than the thumb
/// alone: a 40-pixel switch at the far edge of a settings page is a poor thing
/// to ask a thumb to find.
class RlSwitchRow extends StatelessWidget {
  const RlSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final String label;

  /// Muted second line, for a setting whose name does not explain it.
  final String? subtitle;

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? detail = subtitle;

    return RlPressable(
      onPressed: () => onChanged(!value),
      scale: 0.99,
      highlight: palette.ink.withValues(alpha: 0.04),
      child: Padding(
        // Vertical only, like [RlListRow]: both places this appears — a
        // settings list and a sheet — already inset their contents by the
        // gutter, and insetting again put the label out of line with the rows
        // above and below it.
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: context.typography.bodyLarge),
                  if (detail != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      detail,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Excluded from semantics: the row already announces itself as a
            // toggle, and a nested one would read the setting out twice.
            ExcludeSemantics(
              child: Switch.adaptive(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}
