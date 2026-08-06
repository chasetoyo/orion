import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_pressable.dart';

/// A boxed group of device actions.
///
/// [RlListRow] is the right thing on a settings screen, where a long ruled
/// scroll is the whole page. This screen is a picture of some hardware with a
/// couple of places to go from it, and bare rows under that read as leftovers.
/// Boxing them — and splitting the navigation from the destructive action into
/// separate boxes — makes the grouping the layout rather than a gap.
class DeviceActionGroup extends StatelessWidget {
  const DeviceActionGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                // Clears the icon badge, so the rule separates the labels
                // rather than cutting the column of marks in half.
                indent: AppSpacing.gutter * 2 + 32,
                color: palette.hairline,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One place this screen can take you: a tinted mark, a label, and a chevron.
///
/// The mark is a badge rather than a bare glyph so it matches the readings
/// above it — the same 32pt tinted disc, so the screen reads as one set of
/// parts instead of a hero, a table and a menu that happen to be stacked.
class DeviceActionRow extends StatelessWidget {
  const DeviceActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Overrides the mark and label colour — used for the destructive row.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color mark = tone ?? palette.accent;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      highlight: mark.withValues(alpha: 0.05),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: mark.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: mark),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyLarge?.copyWith(
                  color: tone ?? palette.ink,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}
