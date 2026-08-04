import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// Tightens the rows below it.
///
/// A settings screen is a long scroll where generous rows read well; a sheet is
/// a short list taken in at a glance, and the screen's rhythm leaves it looking
/// gappy. Rows read the density from the tree instead of taking a flag, so a
/// sheet doesn't have to thread one through every row it happens to contain.
class RlRowDensity extends InheritedWidget {
  const RlRowDensity({required this.dense, required super.child, super.key});

  final bool dense;

  static bool isDense(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RlRowDensity>()?.dense ??
      false;

  @override
  bool updateShouldNotify(RlRowDensity oldWidget) => dense != oldWidget.dense;
}

/// A settings/menu row: leading icon, label, optional value and trailing mark.
///
/// Replaces [ListTile], whose padding and typography don't match the rest of
/// the app.
class RlListRow extends StatelessWidget {
  const RlListRow({
    required this.label,
    this.icon,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.tone,
    super.key,
  });

  final String label;
  final IconData? icon;

  /// Muted second line under the label, e.g. what a row leads to.
  final String? subtitle;

  /// Right-aligned secondary text, e.g. the current setting.
  final String? value;

  final Widget? trailing;
  final VoidCallback? onTap;

  /// Overrides the label colour — used for destructive rows.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground = tone ?? palette.ink;
    final bool dense = RlRowDensity.isDense(context);

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      // A row is too big for a 1% scale to register on its own, so it gets a
      // wash as well. The tint is pulled in from the row's own tone, which
      // makes a destructive row flash red rather than neutral.
      highlight: onTap == null
          ? null
          : (tone ?? palette.ink).withValues(alpha: 0.05),
      child: Container(
        // 44pt is the smallest target Apple's HIG will sign off on; the
        // padding alone gets close, but a row with no icon and a short label
        // used to come in under it. A dense row sits on that floor exactly
        // rather than below it.
        constraints: BoxConstraints(minHeight: dense ? 44 : 52),
        // Vertical only: horizontal inset here would push labels out of line
        // with the section headers above them, which share the page gutter.
        padding: EdgeInsets.symmetric(
          vertical: dense ? AppSpacing.sm : AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 19, color: tone ?? palette.inkMuted),
              const SizedBox(width: AppSpacing.lg),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: context.typography.bodyLarge?.copyWith(
                      color: foreground,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      subtitle!,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkFaint,
                ),
              ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ] else if (onTap != null) ...<Widget>[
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

/// One ordering in a filter sheet's sort list.
///
/// Selection works like a radio, with one addition: an ordering that has two
/// directions offers both from the same row, and tapping the row it is already
/// on flips it. Two rows for A–Z and Z–A look near-identical in a list and make
/// the reader compare labels character by character to tell them apart; one row
/// that reads back its current direction doesn't.
class RlSortRow extends StatelessWidget {
  const RlSortRow({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.reversible = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;

  /// Whether a second tap flips the direction. Drives the affordance, so a
  /// one-way ordering doesn't promise something it can't do.
  final bool reversible;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlListRow(
      label: label,
      icon: icon,
      tone: selected ? palette.accent : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Only on the selected row: elsewhere it would advertise a flip that
          // the first tap doesn't perform.
          if (selected && reversible) ...<Widget>[
            Icon(Icons.swap_vert_rounded, size: 18, color: palette.accent),
            const SizedBox(width: AppSpacing.sm),
          ],
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            size: 20,
            color: selected ? palette.accent : palette.inkFaint,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// Small uppercase divider between groups of rows.
class RlSectionHeader extends StatelessWidget {
  const RlSectionHeader({required this.label, this.padding, super.key});

  final String label;

  /// Overrides the gap the header reserves for itself. `RlSheetSection` sets
  /// it because a ruled group already owns the space above its label, and the
  /// default top padding on top of that reads as a hole.
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          padding ??
          EdgeInsets.only(
            top: RlRowDensity.isDense(context) ? AppSpacing.lg : AppSpacing.xl,
            bottom: AppSpacing.sm,
          ),
      child: Text(label.toUpperCase(), style: context.typography.labelSmall),
    );
  }
}
