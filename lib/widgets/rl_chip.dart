import 'package:material_ui/material_ui.dart';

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
  }) : tone = null;

  /// Read-only variant for metadata that isn't a control.
  const RlChip.static({required this.label, this.icon, super.key})
    : selected = false,
      onTap = null,
      tone = null;

  /// Read-only, in a colour of its own — for a state the row is *in* rather
  /// than a filter the user picked. [tone] carries the whole meaning, so it is
  /// required here where it is optional nowhere else.
  const RlChip.status({
    required this.label,
    required Color this.tone,
    this.icon,
    super.key,
  }) : selected = false,
       onTap = null;

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Overrides the selected/unselected colouring entirely. Null everywhere
  /// except [RlChip.status].
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground =
        tone ?? (selected ? palette.accent : palette.inkMuted);

    // A chip you can tap is a control and owes a finger something to hit; a
    // read-only one is a label, and padding it out to match would make the
    // metadata on a row look pressable.
    final bool isControl = onTap != null;

    // A status is a small pill on a quiet fill, its word in the tone — it
    // has to sit beside a lap time without competing with it.
    if (tone case final Color statusTone when !isControl) {
      return Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.quietFill,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        child: Text(
          label,
          style: context.typography.bodySmall?.copyWith(
            fontSize: 12,
            height: 1,
            fontWeight: FontWeight.w700,
            color: statusTone,
          ),
        ),
      );
    }

    final Widget body = AnimatedContainer(
      duration: AppDurations.instant,
      padding: EdgeInsets.symmetric(
        horizontal: isControl ? AppSpacing.lg : AppSpacing.md,
        vertical: isControl ? AppSpacing.md : AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: switch (tone) {
          final Color tone => tone.withValues(alpha: 0.10),
          _ when selected => palette.accent.withValues(alpha: 0.10),
          _ => palette.surfaceRaised,
        },
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        border: Border.all(
          color: tone ?? (selected ? palette.accent : palette.hairline),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // Only bites when a caller stretches a chip to a shared width, where
        // tight constraints override the min size and the label would
        // otherwise sit against the left edge of its own pill.
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: isControl ? 16 : 14, color: foreground),
            SizedBox(width: isControl ? AppSpacing.sm : AppSpacing.xs),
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
