import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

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

    return RlPressable(
      onPressed: onTap,
      darkenOnPress: true,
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
        // used to come in under it.
        constraints: const BoxConstraints(minHeight: 52),
        // Vertical only: horizontal inset here would push labels out of line
        // with the section headers above them, which share the page gutter.
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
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

/// Small uppercase divider between groups of rows.
class RlSectionHeader extends StatelessWidget {
  const RlSectionHeader({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
      child: Text(label.toUpperCase(), style: context.typography.labelSmall),
    );
  }
}
