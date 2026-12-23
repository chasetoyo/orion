import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/score_facts.dart';
import '../widgets/score_dot_chart.dart';
import 'drilldown_parts.dart';
import 'lap_dots.dart';

/// The racing laps with the fitted line drawn through them: whether the
/// session got quicker as it went on.
///
/// The line is the same fit the caption above it quotes — one implementation,
/// so the slope printed and the slope drawn cannot disagree. It is left out
/// when the score found no clear trend, or found one the other way.
class ImprovementDrilldown extends StatelessWidget {
  const ImprovementDrilldown({
    required this.facts,
    required this.score,
    super.key,
  });

  final ScoreFacts facts;
  final double score;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<StoredLap> laps = facts.racingLaps;
    final double? slope = facts.slopeMsPerLap;
    final double? intercept = facts.interceptMs;

    return DrilldownSection(
      title: strings.scoreImprovementChart,
      child: laps.length < 2
          ? DrilldownNote(message: strings.scoreNoLaps)
          : ScoreDotChart(
              header: strings.scoreChartLapTime,
              points: lapDots(
                laps,
                strings: strings,
                colorOf: (StoredLap _, bool isBest) =>
                    isBest ? palette.success : palette.ink,
              ),
              trend:
                  slope == null ||
                      intercept == null ||
                      !facts.trendMatches(score)
                  ? null
                  : (
                      startMs: intercept,
                      endMs: intercept + slope * (laps.length - 1),
                    ),
              startLabel: '${laps.first.lapNumber}',
              endLabel: '${laps.last.lapNumber}',
              axisLabel: strings.scoreChartLap,
              legend: <ScoreDotLegend>[
                (color: palette.ink, label: strings.scoreLegendLap),
                (color: palette.success, label: strings.scoreLegendBest),
              ],
              footnote: strings.scoreChartExcluded,
            ),
    );
  }
}
