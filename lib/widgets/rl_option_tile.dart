import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import 'rl_pressable.dart';

/// A radio expressed as a card: the whole tile is the target, and the choice
/// is shown by the tile's own border and tint rather than by a mark beside it.
///
/// For a choice between two or three things that each deserve a name, a rate
/// and an icon — where a list of rows with a dot on the right would spend the
/// same height saying less. [RlSortRow]'s radio mark is still the right answer
/// for a long list inside a sheet.
class RlOptionTile extends StatelessWidget {
  const RlOptionTile({
    required this.icon,
    required this.label,
    required this.selected,
    this.detail,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;

  /// The small line under the name — a sample rate, a state. Numeric face,
  /// because it is nearly always a figure.
  final String? detail;

  final bool selected;

  /// Null makes the tile inert and dims it, for an option that exists but
  /// cannot be taken yet.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? detail = this.detail;

    final Color foreground = selected ? palette.accent : palette.inkMuted;

    return RlPressable(
      onPressed: onTap,
      // The tile already answers a press by filling with the accent; a scrim
      // on top of that reads as the tile going out rather than lighting up.
      darkenOnPress: false,
      highlight: palette.ink.withValues(alpha: 0.05),
      semanticLabel: detail == null ? label : '$label, $detail',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          // A wash of the accent rather than the accent itself: this is a
          // surface a name and a figure sit on, and a filled tile would make
          // the unselected one look disabled instead of merely unchosen.
          color: selected
              ? Color.alphaBlend(
                  palette.accent.withValues(alpha: 0.12),
                  palette.surfaceRaised,
                )
              : palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          border: Border.all(
            color: selected ? palette.accent : palette.hairline,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 22, color: foreground),
            const SizedBox(height: AppSpacing.md),
            Text(
              label,
              style: context.typography.labelLarge?.copyWith(
                color: selected ? palette.accent : palette.ink,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (detail != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                detail,
                style: AppTypography.numeric(
                  size: 11,
                  color: selected
                      ? palette.accent.withValues(alpha: 0.8)
                      : palette.inkFaint,
                  weight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
