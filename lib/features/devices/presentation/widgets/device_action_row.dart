import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_pressable.dart';

/// The things this screen can do, as one unbroken list.
///
/// No box and no rules but the hairlines between rows: the readings strip above
/// is the only framed thing on the page, and boxing the actions as well gave
/// the screen two competing containers and no hierarchy. A list that sits
/// straight on the canvas puts the weight back on the strip, where the answer
/// a driver came for is.
class DeviceActionGroup extends StatelessWidget {
  const DeviceActionGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Column(
      children: <Widget>[
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              // Clears the icon, so the rule separates labels rather than
              // cutting the column of marks in half.
              indent: 20 + AppSpacing.gutter,
              color: palette.hairline,
            ),
          children[i],
        ],
      ],
    );
  }
}

/// One thing the screen can do: a mark, a label, and — only where the row
/// actually goes somewhere — a chevron.
///
/// Everything here is drawn in ink. A tinted disc behind each icon and a red
/// label on the last row made a list of four ordinary actions read as four
/// separate warnings; the confirmation sheet is where unpairing is treated as
/// destructive, which is the moment it matters.
class DeviceActionRow extends StatelessWidget {
  const DeviceActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showChevron = false,
    this.isBusy = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Whether the row pushes a screen. The chevron is a promise about where the
  /// tap goes, so a row that acts in place must not carry one.
  final bool showChevron;

  /// Swaps the trailing slot for activity and blocks the tap. A connect runs
  /// for long enough that a row which looks idle reads as one that missed the
  /// press.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: isBusy ? null : onTap,
      scale: 0.99,
      highlight: palette.ink.withValues(alpha: 0.04),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: palette.inkMuted),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyLarge?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
            if (isBusy) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              const RlActivityDots(),
            ] else if (showChevron) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.inkFaint,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
