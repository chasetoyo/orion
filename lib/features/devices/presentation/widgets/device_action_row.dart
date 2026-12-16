import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_pressable.dart';

/// The things this screen can do, as one inset list.
class DeviceActionGroup extends StatelessWidget {
  const DeviceActionGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    // One inset card, as on the settings pages: the rows are the same kind of
    // thing as a settings row, so they are boxed the same way. The clip keeps
    // the press wash inside the corners.
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      child: ColoredBox(
        color: palette.surface,
        child: Column(
          children: <Widget>[
            for (int i = 0; i < children.length; i++) ...<Widget>[
              if (i > 0)
                Divider(
                  height: 1,
                  // Clears the icon, so the rule separates labels rather than
                  // cutting the column of marks in half.
                  indent: 20 + AppSpacing.gutter * 2,
                  color: palette.hairline,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                ),
                child: children[i],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One thing the screen can do: a mark, a label, and — only where the row
/// actually goes somewhere — a chevron.
///
/// Drawn in ink, with one exception. Tinted discs behind every icon made a list
/// of ordinary actions read as a list of warnings, so those are gone for good;
/// but the one row that unpairs hardware still has to be told apart from the
/// three that don't, at a glance, before it is pressed. [isDestructive] marks
/// exactly that row and nothing else — the moment a second one appears here,
/// the distinction has stopped meaning anything.
class DeviceActionRow extends StatelessWidget {
  const DeviceActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showChevron = false,
    this.isBusy = false,
    this.isDestructive = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Paints the row in the danger tone. For actions that take something away.
  final bool isDestructive;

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
    final Color tone = isDestructive ? palette.danger : palette.ink;

    return RlPressable(
      onPressed: isBusy ? null : onTap,
      scale: 0.99,
      // The wash carries the tone too, so a destructive row flashes red rather
      // than neutral — the same behaviour as `RlListRow`.
      highlight: tone.withValues(alpha: 0.04),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 20,
              color: isDestructive ? tone : palette.inkMuted,
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyLarge?.copyWith(color: tone),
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
