import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/score_facts.dart';
import '../../application/score_notes.dart';
import '../../application/sector_times.dart';
import '../../application/session_insights_providers.dart';
import '../widgets/graph_title.dart';
import '../widgets/lap_graph.dart';
import '../widgets/score_readout.dart';
import '../widgets/time_chart.dart';
import 'drilldown_parts.dart';
import 'lap_columns.dart';
import 'pace_drilldown.dart' show deltaColor;

/// Every lap with the trend through the clean ones, the start of the session
/// against its end, and which sectors the change came from.
///
/// The trend is left out when the score found no clear one, or found one the
/// other way.
class ImprovementDrilldown extends ConsumerStatefulWidget {
  const ImprovementDrilldown({
    required this.sessionId,
    required this.facts,
    required this.score,
    super.key,
  });

  final String sessionId;
  final ScoreFacts facts;
  final double score;

  @override
  ConsumerState<ImprovementDrilldown> createState() =>
      _ImprovementDrilldownState();
}

class _ImprovementDrilldownState extends ConsumerState<ImprovementDrilldown> {
  /// Null until the driver taps, which leaves the best lap showing.
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = widget.facts;
    final LapColumns columns = LapColumns(facts);
    final ({int count, int firstMs, int lastMs})? ends = facts.ends;
    if (ends == null) return DrilldownNote(message: strings.scoreNoLaps);

    final int selected = (_picked ?? columns.best).clamp(
      0,
      columns.laps.length - 1,
    );
    final StoredLap lap = columns.laps[selected];
    // The first lap that counts: one behind traffic would flatter the rest.
    final StoredLap first = facts.racingLaps.first;
    final int? delta = lap.lapNumber == first.lapNumber
        ? null
        : ScoreNotes.gapMs(lap.durationMs!, first.durationMs!);
    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(widget.sessionId))
        .valueOrNull;
    final List<SectorTimes> sectors = segments == null
        ? const <SectorTimes>[]
        : sectorTimes(segments, cleanLaps: facts.racingLapNumbers);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScoreReadout(
          label: strings.scoreChartLapNumber(lap.lapNumber),
          value: LapTime.fromMilliseconds(lap.durationMs!).shortLabel,
          aside: delta == null ? null : ScoreNotes.signedSeconds(delta),
          asideColor: deltaColor(context.palette, delta),
        ),
        const SizedBox(height: AppSpacing.md),
        GraphTitle(strings.scoreLapTimes),
        TimeChart(
          height: 270,
          filled: true,
          points: columns.points,
          selected: selected,
          onSelected: (int i) => setState(() => _picked = i),
          semanticLabel: strings.scoreLapTimes,
          trend: columns.trend(widget.score),
        ),
        const SizedBox(height: AppSpacing.lg),
        DrilldownGrid(
          children: <Widget>[
            DrilldownStat(
              label: strings.scoreFirstLaps(ends.count),
              value: LapTime.fromMilliseconds(ends.firstMs).shortLabel,
            ),
            DrilldownStat(
              label: strings.scoreLastLaps(ends.count),
              value: LapTime.fromMilliseconds(ends.lastMs).shortLabel,
            ),
          ],
        ),
        if (sectors.isNotEmpty)
          DrilldownSection(
            title: strings.scoreBySector,
            trailing: switch (perLapChange(strings, facts, widget.score)) {
              final String change => DrilldownAside(change),
              null => null,
            },
            child: DrilldownGrid(
              children: <Widget>[
                for (final SectorTimes sector in sectors)
                  _SectorBox(
                    sector: sector,
                    timesMs: columns.sector(sector.byLap),
                    changeMs: sector.changeMs(ends.count),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "−0.27s a lap". Null when the score found no trend to put a figure on.
String? perLapChange(AppStrings strings, ScoreFacts facts, double? score) =>
    facts.trendMatches(score)
    ? strings.scorePerLap(
        ScoreNotes.signedSeconds(facts.slopeMsPerLap!.round()),
      )
    : null;

class _SectorBox extends StatelessWidget {
  const _SectorBox({
    required this.sector,
    required this.timesMs,
    required this.changeMs,
  });

  final SectorTimes sector;
  final List<int?> timesMs;

  /// The end of the session against its start. Null with too few laps here.
  final int? changeMs;

  @override
  Widget build(BuildContext context) {
    final String name = context.strings.scoreSector(sector.number);
    return DrilldownBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(name, style: scoreLabelStyle(context))),
              if (changeMs case final int ms)
                Text(
                  ScoreNotes.signedSeconds(ms),
                  style: AppTypography.numeric(
                    size: 16,
                    color: deltaColor(context.palette, ms),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LapGraph(
            timesMs: timesMs,
            height: 60,
            semanticLabel: context.strings.scoreSectorGraph(name),
          ),
        ],
      ),
    );
  }
}
