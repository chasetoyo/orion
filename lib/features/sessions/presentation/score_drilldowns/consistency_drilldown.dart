import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/corner_speeds.dart';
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

/// Every lap against the range they usually fall in, then the same for each
/// sector, then the turns whose speed varied most.
class ConsistencyDrilldown extends ConsumerStatefulWidget {
  const ConsistencyDrilldown({
    required this.sessionId,
    required this.facts,
    super.key,
  });

  final String sessionId;
  final ScoreFacts facts;

  @override
  ConsumerState<ConsistencyDrilldown> createState() =>
      _ConsistencyDrilldownState();
}

class _ConsistencyDrilldownState extends ConsumerState<ConsistencyDrilldown> {
  /// Null until the driver taps, which leaves the best lap showing.
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = widget.facts;
    final LapColumns columns = LapColumns(facts);
    final double? mean = facts.meanMs;
    final double? spread = facts.spreadMs;
    if (columns.laps.length < 2 || mean == null || spread == null) {
      return DrilldownNote(message: strings.scoreNoLaps);
    }

    final int selected = (_picked ?? columns.best).clamp(
      0,
      columns.laps.length - 1,
    );
    final int lapNumber = columns.laps[selected].lapNumber;
    final int lapMs = columns.laps[selected].durationMs!;
    final List<SectorTimes> sectors = switch (ref
        .watch(sessionSegmentsProvider(widget.sessionId))
        .valueOrNull) {
      final ApiSessionSegments segments => sectorTimes(
        segments,
        cleanLaps: facts.racingLapNumbers,
      ),
      null => const <SectorTimes>[],
    };
    final List<CornerSpeedRange> corners = switch (ref
        .watch(sessionCornersProvider(widget.sessionId))
        .valueOrNull) {
      final ApiSessionCorners corners => cornerSpeedRanges(
        corners,
        cleanLaps: facts.racingLapNumbers,
      ),
      null => const <CornerSpeedRange>[],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScoreReadout(
          label: strings.scoreChartLapNumber(lapNumber),
          value: LapTime.fromMilliseconds(lapMs).shortLabel,
          aside: ScoreNotes.signedSeconds((lapMs - mean).round()),
        ),
        const SizedBox(height: AppSpacing.md),
        GraphTitle(strings.scoreLapTimes),
        TimeChart(
          points: columns.points,
          selected: selected,
          onSelected: (int i) => setState(() => _picked = i),
          semanticLabel: strings.scoreLapTimes,
          bandMs: columns.band,
          meanMs: mean,
        ),
        const SizedBox(height: AppSpacing.lg),
        DrilldownGrid(
          children: <Widget>[
            DrilldownStat(
              label: strings.scoreAverage,
              value: LapTime.fromMilliseconds(mean.round()).shortLabel,
            ),
            DrilldownStat(
              label: strings.scoreSpread,
              value: ScoreNotes.spread(spread),
              unit: strings.scoreSecondsUnit,
            ),
          ],
        ),
        if (sectors.isNotEmpty)
          DrilldownSection(
            title: strings.scoreBySector,
            trailing: DrilldownAside(strings.scoreChartLapNumber(lapNumber)),
            child: _Sectors(
              sectors: sectors,
              columns: columns,
              selected: selected,
            ),
          ),
        if (corners.isNotEmpty)
          DrilldownSection(
            title: strings.scoreCornerSpeed,
            trailing: DrilldownAside(strings.scoreCornerSpeedGap),
            child: _CornerSpeeds(corners: corners),
          ),
      ],
    );
  }
}

class _Sectors extends StatelessWidget {
  const _Sectors({
    required this.sectors,
    required this.columns,
    required this.selected,
  });

  final List<SectorTimes> sectors;
  final LapColumns columns;
  final int selected;

  @override
  Widget build(BuildContext context) {
    // One scale for all of them, so a sector that looks uneven is. The clean
    // laps set it: one lap behind traffic would flatten all the others.
    final double span = sectors
        .map((SectorTimes s) {
          final (double low, double high) = _band(s) ?? (s.meanMs, s.meanMs);
          return math.max(high, s.worstMs.toDouble()) -
              math.min(low, s.bestMs.toDouble());
        })
        .reduce(math.max);
    return DrilldownGrid(
      children: <Widget>[
        for (final SectorTimes sector in sectors)
          _SectorBox(
            sector: sector,
            timesMs: columns.sector(sector.byLap),
            selected: selected,
            spanMs: span,
          ),
      ],
    );
  }
}

(double, double)? _band(SectorTimes sector) => switch (sector.spreadMs) {
  final double spread when spread > 0 => (
    sector.meanMs - spread,
    sector.meanMs + spread,
  ),
  _ => null,
};

/// One sector: the chosen lap's time over every lap's, against the range they
/// usually fall in.
class _SectorBox extends StatelessWidget {
  const _SectorBox({
    required this.sector,
    required this.timesMs,
    required this.selected,
    required this.spanMs,
  });

  final SectorTimes sector;
  final List<int?> timesMs;
  final int selected;
  final double spanMs;

  static const double _height = 88;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? spread = sector.spreadMs;
    final int? time = timesMs[selected];
    final (double, double)? band = _band(sector);
    final LapGraphScale scale = LapGraphScale.of(
      timesMs,
      bandMs: band,
      spanMs: spanMs,
    )!;
    final String name = strings.scoreSector(sector.number);

    return DrilldownBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(name, style: scoreLabelStyle(context))),
              if (spread != null)
                Text(
                  ScoreNotes.spread(spread),
                  style: AppTypography.numeric(
                    size: 14,
                    color: palette.inkMuted,
                    weight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            time == null ? '—' : LapTime.fromMilliseconds(time).shortLabel,
            style: AppTypography.numeric(
              size: 26,
              color: palette.ink,
            ).copyWith(letterSpacing: -0.8),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: LapGraph(
                  timesMs: timesMs,
                  height: _height,
                  selected: selected,
                  bandMs: band,
                  spanMs: spanMs,
                  semanticLabel: strings.scoreSectorGraph(name),
                ),
              ),
              if (band != null) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                _BandEdges(
                  low: band.$1,
                  high: band.$2,
                  top: scale.y(band.$1, _height),
                  bottom: scale.y(band.$2, _height),
                  height: _height,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The usual range's two times, level with its edges.
class _BandEdges extends StatelessWidget {
  const _BandEdges({
    required this.low,
    required this.high,
    required this.top,
    required this.bottom,
    required this.height,
  });

  final double low;
  final double high;
  final double top;
  final double bottom;
  final double height;

  @override
  Widget build(BuildContext context) {
    final double line = MediaQuery.textScalerOf(context).scale(12);
    // A narrow range would print one time over the other.
    final double spare = math.max(0, line + 2 - (bottom - top)) / 2;
    Widget edge(double ms) => Text(
      LapTime.fromMilliseconds(ms.round()).tenthsLabel,
      style: AppTypography.numeric(
        size: 12,
        color: context.palette.inkMuted,
        weight: FontWeight.w500,
      ),
    );
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // Gives the stack its width.
          Opacity(opacity: 0, child: edge(high)),
          Positioned(right: 0, top: top - spare - line / 2, child: edge(low)),
          Positioned(
            right: 0,
            top: bottom + spare - line / 2,
            child: edge(high),
          ),
        ],
      ),
    );
  }
}

/// The turns whose slowest speed moved most between laps.
class _CornerSpeeds extends ConsumerWidget {
  const _CornerSpeeds({required this.corners});

  /// Most varied first. Never empty.
  final List<CornerSpeedRange> corners;

  static const int _shown = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final double most = corners.first.gapMph;
    final List<CornerSpeedRange> shown = corners.take(_shown).toList();

    return DrilldownBox(
      child: Column(
        children: <Widget>[
          for (final (int i, CornerSpeedRange corner)
              in shown.indexed) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: strings.turnNumber(corner.number),
                      style: context.typography.titleMedium?.copyWith(
                        fontSize: 15,
                      ),
                      children: <InlineSpan>[
                        TextSpan(
                          text: '   ${_range(corner, units, strings)}',
                          style: scoreLabelStyle(context),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  _speed(
                    _shownSpeed(corner.gapMph, units).toStringAsFixed(1),
                    units,
                    strings,
                  ),
                  style: AppTypography.numeric(size: 16, color: palette.ink),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _Share(value: most <= 0 ? 0 : corner.gapMph / most),
          ],
        ],
      ),
    );
  }

  static double _shownSpeed(double mph, UnitSystem units) => switch (units) {
    UnitSystem.imperial => mph,
    UnitSystem.metric => Speed.fromMph(mph).kph,
  };

  static String _range(
    CornerSpeedRange corner,
    UnitSystem units,
    AppStrings strings,
  ) {
    final int low = _shownSpeed(corner.lowMph, units).round();
    final int high = _shownSpeed(corner.highMph, units).round();
    return _speed(low == high ? '$low' : '$low–$high', units, strings);
  }

  static String _speed(String figure, UnitSystem units, AppStrings strings) =>
      switch (units) {
        UnitSystem.imperial => strings.sessionSummaryTopSpeedMph(figure),
        UnitSystem.metric => strings.sessionSummaryTopSpeedKph(figure),
      };
}

/// A bar filled to [value], 0 to 1.
class _Share extends StatelessWidget {
  const _Share({required this.value});

  final double value;

  static const BorderRadius _corners = BorderRadius.all(Radius.circular(4));

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.quietFill,
          borderRadius: _corners,
        ),
        child: FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: value.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.palette.accent,
              borderRadius: _corners,
            ),
          ),
        ),
      ),
    );
  }
}
