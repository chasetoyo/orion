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
    this.value,
    this.trailing,
    this.onTap,
    this.tone,
    super.key,
  });

  final String label;
  final IconData? icon;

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
      scale: 0.99,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 19, color: tone ?? palette.inkMuted),
              const SizedBox(width: AppSpacing.lg),
            ],
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyLarge?.copyWith(
                  color: foreground,
                ),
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
      padding: const EdgeInsets.only(
        top: AppSpacing.xl,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        label.toUpperCase(),
        style: context.typography.labelSmall,
      ),
    );
  }
}
