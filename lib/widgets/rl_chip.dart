import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// A small selectable pill.
///
/// Used for the track-type filter and for compact metadata. Not Material's
/// [FilterChip]: that brings its own check animation, ripple and shape.
class RlChip extends StatelessWidget {
  const RlChip({
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    super.key,
  });

  /// Read-only variant for metadata that isn't a control.
  const RlChip.static({required this.label, this.icon, super.key})
    : selected = false,
      onTap = null;

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground = selected ? palette.accent : palette.inkMuted;

    final Widget body = AnimatedContainer(
      duration: AppDurations.instant,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: selected
            ? palette.accent.withValues(alpha: 0.10)
            : palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
        border: Border.all(
          color: selected ? palette.accent : palette.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: context.typography.labelMedium?.copyWith(
              color: foreground,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return body;

    return RlPressable(
      onPressed: onTap,
      scale: 0.95,
      semanticLabel: label,
      child: body,
    );
  }
}
