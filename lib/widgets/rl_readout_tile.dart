import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// One figure inside a card: a mark, the number, and what the number is of.
///
/// The quiet sibling of [RlStatTile] — that one is a card in its own right,
/// bordered and standing on the page background. This one is a raised patch
/// *within* a card, which is why it has no border and no shadow: two boxed
/// surfaces nested inside each other read as a mistake, and the tone step
/// alone is enough to say the figure is set into the panel.
class RlReadoutTile extends StatelessWidget {
  const RlReadoutTile({
    required this.value,
    required this.label,
    this.icon,
    this.tone,
    super.key,
  });

  final String value;
  final String label;

  /// Optional leading mark. Omitted where the label alone already says what
  /// the figure is, which on a narrow tile is most of the time.
  final IconData? icon;

  /// Overrides the value's colour, for a figure that is itself a status —
  /// a voltage the adapter is not reporting, say.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final IconData? mark = icon;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
      ),
      child: Row(
        children: <Widget>[
          if (mark != null) ...<Widget>[
            Icon(mark, size: 18, color: palette.inkFaint),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  value,
                  style: AppTypography.numeric(
                    size: 18,
                    color: tone ?? palette.ink,
                    weight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label.toUpperCase(),
                  style: context.typography.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
