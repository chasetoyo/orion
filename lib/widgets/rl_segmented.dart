import 'package:flutter/material.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// One position of an [RlSegmented].
@immutable
class RlSegment {
  const RlSegment({required this.label, this.icon});

  final String label;
  final IconData? icon;
}

/// A full-width control with one thumb that slides between equal segments.
///
/// Not a row of chips. Chips are a set you pick out of — the row is as wide
/// as its contents, and nothing about it says the options are exclusive. This
/// is a single setting with two or three answers, and the thumb travelling
/// between them is the whole message: one control in different positions,
/// rather than several buttons that happen to be adjacent.
class RlSegmented extends StatelessWidget {
  const RlSegmented({
    required this.segments,
    required this.selectedIndex,
    required this.onSelected,
    this.semanticLabel,
    super.key,
  }) : assert(segments.length > 1, 'a segmented control needs two positions');

  final List<RlSegment> segments;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// What the whole control is for — "Discipline" — as opposed to what each
  /// position says. Read out before the segments themselves.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int count = segments.length;

    // The thumb is aligned rather than positioned so it never needs the track's
    // measured width: -1 is the left edge, 1 the right, and the fractional box
    // below takes exactly its share of whatever the row turned out to be.
    final double x = -1 + 2 * selectedIndex / (count - 1);

    return Semantics(
      container: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surfaceRaised,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          border: Border.all(color: palette.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: Alignment(x, 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppDurations.quick,
                  curve: AppCurves.standard,
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.12),
                        // One step below the track's, so the thumb's corners
                        // stay concentric inside the 4pt inset rather than
                        // cutting across it.
                        borderRadius: const BorderRadius.all(
                          Radius.circular(AppRadii.lg),
                        ),
                        border: Border.all(color: palette.accent),
                      ),
                    ),
                  ),
                ),
              ),
              // The only unpositioned child, so the stack takes its height from
              // the segments and the thumb follows.
              Row(
                children: <Widget>[
                  for (int i = 0; i < count; i++)
                    Expanded(
                      child: _Segment(
                        segment: segments[i],
                        selected: i == selectedIndex,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.onTap,
  });

  final RlSegment segment;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tint = selected ? palette.accent : palette.inkMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: segment.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // Same reasoning as the tab bar: a tick for a change, silence for a
          // tap on the position already in force.
          if (!selected) AppHaptics.selection();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (segment.icon != null) ...<Widget>[
                Icon(segment.icon, size: 16, color: tint),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: AppDurations.quick,
                  curve: AppCurves.standard,
                  style:
                      context.typography.labelMedium?.copyWith(
                        color: tint,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ) ??
                      const TextStyle(),
                  child: Text(
                    segment.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
