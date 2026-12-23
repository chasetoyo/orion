import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';

/// The lap × segment matrix as one stacked bar per lap.
///
/// Segment times are anchored to interpolated boundary crossings, so they sum
/// to the lap's recorded duration rather than to the sum of whichever samples
/// happened to fall inside each stretch. That is what makes a stacked bar
/// honest here — every bar's total *is* the lap time, and comparing two bars
/// compares two laps. A lap can lack a segment, when it was cut short or its GPS
/// dropped out at a boundary; its bar is short and no total is shown.
///
/// The driver's quickest time in each segment is marked, because that is the
/// lap the theoretical best is assembled from: seeing the marks scattered
/// across four different laps is the same fact the theoretical best states as
/// a number.
class SegmentMatrix extends StatelessWidget {
  const SegmentMatrix({required this.segments, super.key});

  final ApiSessionSegments segments;

  @override
  Widget build(BuildContext context) {
    final Map<int, List<ApiLapSegment>> byLap = segments.byLap;
    final List<int> lapNumbers = byLap.keys.toList()..sort();
    if (lapNumbers.isEmpty) return const SizedBox.shrink();

    final Map<int, int> bestBySegment = _bestBySegment(byLap);

    // One scale for every bar, so a slow lap is visibly longer rather than
    // being renormalised into looking the same as a quick one.
    int longest = 0;
    for (final List<ApiLapSegment> lap in byLap.values) {
      final int total = lap.fold<int>(
        0,
        (int sum, ApiLapSegment s) => sum + s.durationMs,
      );
      if (total > longest) longest = total;
    }
    if (longest <= 0) return const SizedBox.shrink();

    return Column(
      children: <Widget>[
        for (final int lapNumber in lapNumbers)
          _LapBar(
            lapNumber: lapNumber,
            lapSegments: byLap[lapNumber]!,
            segmentCount: segments.segmentCount,
            longestMs: longest,
            bestBySegment: bestBySegment,
          ),
      ],
    );
  }

  /// The quickest time recorded in each segment, across every lap in the
  /// matrix — the same set the theoretical best sums.
  static Map<int, int> _bestBySegment(Map<int, List<ApiLapSegment>> byLap) {
    final Map<int, int> best = <int, int>{};
    for (final List<ApiLapSegment> lap in byLap.values) {
      for (final ApiLapSegment segment in lap) {
        final int? current = best[segment.segmentIndex];
        if (current == null || segment.durationMs < current) {
          best[segment.segmentIndex] = segment.durationMs;
        }
      }
    }
    return best;
  }
}

class _LapBar extends StatelessWidget {
  const _LapBar({
    required this.lapNumber,
    required this.lapSegments,
    required this.segmentCount,
    required this.longestMs,
    required this.bestBySegment,
  });

  final int lapNumber;
  final List<ApiLapSegment> lapSegments;
  final int segmentCount;
  final int longestMs;
  final Map<int, int> bestBySegment;

  static const double _height = 22;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int total = lapSegments.fold<int>(
      0,
      (int sum, ApiLapSegment s) => sum + s.durationMs,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 52,
            child: Text(
              strings.segmentsLapLabel(lapNumber),
              style: context.typography.labelSmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (total / longestMs).clamp(0.05, 1.0),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.sm),
                ),
                child: SizedBox(
                  height: _height,
                  child: Row(
                    children: <Widget>[
                      for (final ApiLapSegment segment in lapSegments)
                        Expanded(
                          flex: segment.durationMs.clamp(1, 1 << 30),
                          child: _Cell(
                            isBest:
                                bestBySegment[segment.segmentIndex] ==
                                segment.durationMs,
                            // Alternating tones separate adjacent segments
                            // without adding a colour meaning: the delta hues
                            // are spoken for, and a rainbow here would invent
                            // a vocabulary nothing else in the app shares.
                            isEven: segment.segmentIndex.isEven,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 64,
            child: Text(
              lapSegments.length < segmentCount
                  ? '—'
                  : LapTime.fromMilliseconds(total).label,
              textAlign: TextAlign.right,
              style: AppTypography.numeric(size: 12, color: palette.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.isBest, required this.isEven});

  final bool isBest;
  final bool isEven;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 0.5),
      decoration: BoxDecoration(
        color: isBest
            ? palette.best
            : isEven
            ? palette.surfaceRaised
            : palette.hairline,
      ),
    );
  }
}
