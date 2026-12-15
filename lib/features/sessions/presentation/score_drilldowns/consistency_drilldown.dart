import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/score_facts.dart';
import '../../application/session_insights_providers.dart';
import '../widgets/score_dot_chart.dart';
import 'drilldown_parts.dart';
import 'lap_dots.dart';

/// The racing laps against the band one standard deviation wide, then the
/// sectors that varied most from lap to lap.
class ConsistencyDrilldown extends StatelessWidget {
  const ConsistencyDrilldown({
    required this.sessionId,
    required this.summary,
    required this.facts,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final ScoreFacts facts;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<StoredLap> laps = facts.racingLaps;
    final double? mean = facts.meanMs;
    final double? spread = facts.spreadMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrilldownSection(
          title: strings.scoreConsistencyChart,
          child: laps.length < 2
              ? DrilldownNote(message: strings.scoreNoLaps)
              : ScoreDotChart(
                  header: strings.scoreChartLapTime,
                  points: lapDots(
                    laps,
                    strings: strings,
                    colorOf: (StoredLap lap, bool isBest) => isBest
                        ? palette.success
                        : facts.isOutlier(lap.durationMs!)
                        ? palette.inkFaint
                        : palette.ink,
                  ),
                  bandMs: mean == null || spread == null
                      ? null
                      : (mean - spread, mean + spread),
                  meanMs: mean,
                  startLabel: '${laps.first.lapNumber}',
                  endLabel: '${laps.last.lapNumber}',
                  axisLabel: strings.scoreChartLap,
                  legend: <ScoreDotLegend>[
                    (color: palette.ink, label: strings.scoreLegendInRange),
                    (
                      color: palette.inkFaint,
                      label: strings.scoreLegendOutlier,
                    ),
                    (color: palette.success, label: strings.scoreLegendBest),
                  ],
                  footnote: strings.scoreChartExcluded,
                ),
        ),
        _LeastConsistent(
          sessionId: sessionId,
          summary: summary,
          racingLapNumbers: <int>{
            for (final StoredLap lap in laps) lap.lapNumber,
          },
        ),
      ],
    );
  }
}

/// The sectors whose times moved most across the racing laps — where the
/// spread above actually comes from.
class _LeastConsistent extends ConsumerWidget {
  const _LeastConsistent({
    required this.sessionId,
    required this.summary,
    required this.racingLapNumbers,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final Set<int> racingLapNumbers;

  static const int _shown = 3;
  static const int _minimumLaps = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    // A layout with nothing to split the lap by says so, and is not fetched.
    if ((summary.segmentCount ?? 0) == 0) {
      return DrilldownSection(
        title: strings.scoreLeastConsistent,
        child: DrilldownNote(message: strings.scoreLeastConsistentNoSplits),
      );
    }

    final AsyncValue<ApiSessionSegments> segments = ref.watch(
      sessionSegmentsProvider(sessionId),
    );
    final ApiSessionSegments? value = segments.valueOrNull;
    // Still loading, or failed: the chart above stands on its own.
    if (value == null) return const SizedBox.shrink();

    final List<_SectorSpread> ranked = _rank(value);

    return DrilldownSection(
      title: strings.scoreLeastConsistent,
      child: ranked.isEmpty
          ? DrilldownNote(message: strings.scoreLeastConsistentTooFew)
          : Column(
              children: <Widget>[
                for (final _SectorSpread s in ranked.take(_shown))
                  DrilldownFigureRow(
                    // Zero-based on the wire; drivers count sectors from one.
                    label: strings.scoreLeastConsistentRow(s.index + 1),
                    aside: strings.scoreLeastConsistentRange(
                      LapTime.fromMilliseconds(s.bestMs).shortLabel,
                      LapTime.fromMilliseconds(s.worstMs).shortLabel,
                    ),
                    value: strings.scoreLeastConsistentSpread(
                      (s.spreadMs / 1000).toStringAsFixed(2),
                    ),
                  ),
              ],
            ),
    );
  }

  /// One standard deviation per sector, over the same laps the score counts.
  List<_SectorSpread> _rank(ApiSessionSegments segments) {
    final Map<int, List<int>> bySector = <int, List<int>>{};
    for (final ApiLapSegment s in segments.segments) {
      if (!racingLapNumbers.contains(s.lapNumber)) continue;
      bySector.putIfAbsent(s.segmentIndex, () => <int>[]).add(s.durationMs);
    }
    final List<_SectorSpread> out =
        <_SectorSpread>[
          for (final MapEntry<int, List<int>> e in bySector.entries)
            if (e.value.length >= _minimumLaps)
              _SectorSpread.of(e.key, e.value),
        ]..sort(
          (_SectorSpread a, _SectorSpread b) =>
              b.spreadMs.compareTo(a.spreadMs),
        );
    return out;
  }
}

class _SectorSpread {
  const _SectorSpread({
    required this.index,
    required this.spreadMs,
    required this.bestMs,
    required this.worstMs,
  });

  factory _SectorSpread.of(int index, List<int> times) {
    final double mean = times.reduce((int a, int b) => a + b) / times.length;
    double sum = 0;
    for (final int t in times) {
      sum += (t - mean) * (t - mean);
    }
    return _SectorSpread(
      index: index,
      spreadMs: math.sqrt(sum / (times.length - 1)),
      bestMs: times.reduce(math.min),
      worstMs: times.reduce(math.max),
    );
  }

  final int index;
  final double spreadMs;
  final int bestMs;
  final int worstMs;
}
