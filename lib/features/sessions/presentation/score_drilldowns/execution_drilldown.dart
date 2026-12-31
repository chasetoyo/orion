import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/driving_line.dart';
import '../../application/lap_trace.dart';
import '../../application/lap_trace_providers.dart';
import '../../application/score_facts.dart';
import '../../application/score_notes.dart';
import '../../application/sector_times.dart';
import '../../application/session_insights_providers.dart';
import '../../application/session_time_lost.dart';
import '../widgets/graph_title.dart';
import '../widgets/score_readout.dart';
import '../widgets/speed_chart.dart';
import 'drilldown_parts.dart';

/// The best lap against the best sectors put together: the whole lap or one
/// sector at a time, then how far each sector's times ranged.
class ExecutionDrilldown extends ConsumerStatefulWidget {
  const ExecutionDrilldown({
    required this.sessionId,
    required this.summary,
    required this.facts,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final ScoreFacts facts;

  @override
  ConsumerState<ExecutionDrilldown> createState() => _ExecutionDrilldownState();
}

class _ExecutionDrilldownState extends ConsumerState<ExecutionDrilldown> {
  /// 0 is the whole lap, then the sectors in order.
  int _picked = 0;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = widget.facts;
    final int? lapNumber = facts.bestLapNumber;
    final int? best = widget.summary.bestLapMs;
    final int? optimal = widget.summary.theoreticalBestMs;
    if (lapNumber == null || best == null || optimal == null) {
      return DrilldownNote(message: strings.scoreNoLaps);
    }

    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(widget.sessionId))
        .valueOrNull;
    final List<SectorTimes> sectors = segments == null
        ? const <SectorTimes>[]
        : sectorTimes(segments, cleanLaps: facts.racingLapNumbers);
    final SessionTimeLost? lost = ref
        .watch(sessionTimeLostProvider(widget.sessionId))
        .valueOrNull;
    final int picked = _picked.clamp(0, sectors.length);
    final SectorTimes? sector = picked == 0 ? null : sectors[picked - 1];
    final int? time = sector == null ? best : sector.byLap[lapNumber];
    // Timed apart from the lap, so the sectors can add up to a hair over it.
    final int? loss = sector == null
        ? math.max(0, ScoreNotes.gapMs(best, optimal))
        : sector.lostMs(lapNumber);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (sectors.length > 1) ...<Widget>[
          _Zones(
            labels: <String>[
              strings.scoreZoneLap,
              for (final SectorTimes s in sectors)
                strings.scoreSectorShort(s.number),
            ],
            selected: picked,
            onSelected: (int i) => setState(() => _picked = i),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        ScoreReadout(
          label: sector == null
              ? strings.scoreChartLapNumber(lapNumber)
              : strings.scoreSector(sector.number),
          value: time == null ? '—' : LapTime.fromMilliseconds(time).shortLabel,
          aside: switch (loss) {
            null => null,
            0 => strings.scoreBest,
            final int ms => ScoreNotes.signedSeconds(ms),
          },
          asideColor: loss == 0 ? context.palette.best : context.palette.danger,
        ),
        if (lost != null)
          _Speed(lost: lost, lapNumber: lapNumber, sector: sector?.index),
        const SizedBox(height: AppSpacing.lg),
        DrilldownGrid(
          children: <Widget>[
            DrilldownStat(
              label: strings.scoreBestLap,
              value: LapTime.fromMilliseconds(best).shortLabel,
              color: context.palette.success,
            ),
            DrilldownStat(
              label: strings.scoreOptimalLap,
              value: LapTime.fromMilliseconds(
                math.min(best, optimal),
              ).shortLabel,
              color: context.palette.best,
            ),
          ],
        ),
        if (sectors.isNotEmpty)
          DrilldownSection(
            title: strings.scoreSectorRange,
            trailing: DrilldownKey(
              color: context.palette.ink,
              label: strings.scoreChartLapNumber(lapNumber),
            ),
            child: _Ranges(sectors: sectors, lapNumber: lapNumber),
          ),
      ],
    );
  }
}

/// The whole lap, then each sector, as one row of buttons. It scrolls
/// sideways on a layout with more sectors than fit.
class _Zones extends StatelessWidget {
  const _Zones({
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  static const double _gap = 3;

  @override
  Widget build(BuildContext context) {
    final double least = MediaQuery.textScalerOf(context).scale(52);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double share =
            (box.maxWidth - _gap * (labels.length - 1)) / labels.length;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < labels.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: _gap),
                SizedBox(
                  width: math.max(least, share),
                  child: _Zone(
                    label: labels[i],
                    selected: i == selected,
                    onTap: () => onSelected(i),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Zone extends StatelessWidget {
  const _Zone({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!selected) AppHaptics.selection();
          onTap();
        },
        // The button is drawn shorter than the 44 points a finger needs.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? palette.accent : palette.quietFill,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.md),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: context.typography.labelMedium?.copyWith(
                  color: selected ? palette.onAccent : palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The best lap's speed over the best sectors', for the lap or one sector.
/// Empty when the laps can't be placed on the track.
class _Speed extends ConsumerWidget {
  const _Speed({required this.lost, required this.lapNumber, this.sector});

  final SessionTimeLost lost;
  final int lapNumber;

  /// Zero-based. Null for the whole lap.
  final int? sector;

  /// Enough for a line that looks drawn rather than stepped.
  static const int _points = 240;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final LapTrace? lap = lost.traces[lapNumber];
    final DrivingLine? line = lost.line;
    // Every sector's place, or none: a line with a sector missing would say
    // the car stood still there.
    final List<({BestSector sector, double startM, double endM})> placed =
        <({BestSector sector, double startM, double endM})>[
          for (final BestSector s in lost.sectors)
            if ((s.startM, s.endM) case (
              final double from,
              final double to,
            ) when to > from)
              (sector: s, startM: from, endM: to),
        ];
    if (lap == null || line == null || placed.length != lost.sectors.length) {
      return const SizedBox.shrink();
    }

    final double fromM = sector == null ? 0 : placed[sector!].startM;
    final double toM = sector == null ? line.lengthM : placed[sector!].endM;
    double? shown(double? mph) => switch ((mph, units)) {
      (null, _) => null,
      (final double v, UnitSystem.imperial) => v,
      (final double v, UnitSystem.metric) => Speed.fromMph(v).kph,
    };
    double? bestAt(double atM) {
      for (final ({BestSector sector, double startM, double endM}) s
          in placed) {
        if (atM <= s.endM) return lost.traces[s.sector.lapNumber]?.mphAt(atM);
      }
      return null;
    }

    final List<double> metres = <double>[
      for (int i = 0; i <= _points; i++) fromM + (toM - fromM) * i / _points,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.md),
        GraphTitle(
          strings.freeDriveSpeedIn(switch (units) {
            UnitSystem.imperial => strings.unitMphShort,
            UnitSystem.metric => strings.unitKphShort,
          }),
        ),
        SpeedChart(
          fromM: fromM,
          toM: toM,
          lap: <double?>[for (final double m in metres) shown(lap.mphAt(m))],
          best: <double?>[for (final double m in metres) shown(bestAt(m))],
          semanticLabel: strings.scoreSpeedChart(lapNumber),
          dividersM: <double>[
            if (sector == null)
              for (final ({BestSector sector, double startM, double endM}) s
                  in placed.skip(1))
                s.startM,
          ],
          labels: <SpeedChartLabel>[
            if (sector == null)
              for (final ({BestSector sector, double startM, double endM}) s
                  in placed)
                (
                  atM: (s.startM + s.endM) / 2,
                  text: strings.scoreSectorShort(s.sector.number),
                )
            else
              for (final TurnStretch turn in line.turns)
                if (turn.apexM >= fromM && turn.apexM <= toM)
                  (atM: turn.apexM, text: strings.scoreTurnShort(turn.number)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            DrilldownKey(
              color: context.palette.ink,
              label: strings.scoreChartLapNumber(lapNumber),
            ),
            DrilldownKey(
              color: context.palette.best,
              label: strings.scoreBestSectors,
            ),
          ],
        ),
      ],
    );
  }
}

/// Each sector from its best time to its slowest, with the best lap's own time
/// marked between them.
class _Ranges extends StatelessWidget {
  const _Ranges({required this.sectors, required this.lapNumber});

  final List<SectorTimes> sectors;
  final int lapNumber;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    // One scale, so a sector with twice the range has twice the bar.
    final int widest = sectors
        .map((SectorTimes s) => s.worstMs - s.bestMs)
        .reduce(math.max);

    return DrilldownBox(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
          horizontalInside: BorderSide(color: palette.hairline),
        ),
        columnWidths: const <int, TableColumnWidth>{
          0: IntrinsicColumnWidth(),
          1: IntrinsicColumnWidth(),
          2: FlexColumnWidth(),
          3: IntrinsicColumnWidth(),
        },
        children: <TableRow>[
          for (final SectorTimes s in sectors)
            TableRow(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: AppSpacing.lg,
                    bottom: AppSpacing.lg,
                    end: AppSpacing.md,
                  ),
                  child: Text(
                    strings.scoreSectorShort(s.number),
                    style: context.typography.titleMedium?.copyWith(
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  LapTime.fromMilliseconds(s.bestMs).shortLabel,
                  style: AppTypography.numeric(size: 15, color: palette.best),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: CustomPaint(
                    size: const Size(double.infinity, 20),
                    painter: _RangePainter(
                      spanMs: s.worstMs - s.bestMs,
                      markMs: s.lostMs(lapNumber),
                      widestMs: math.max(1, widest),
                      palette: palette,
                    ),
                  ),
                ),
                Text(
                  LapTime.fromMilliseconds(s.worstMs).shortLabel,
                  textAlign: TextAlign.end,
                  style: AppTypography.numeric(
                    size: 15,
                    color: palette.inkMuted,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RangePainter extends CustomPainter {
  const _RangePainter({
    required this.spanMs,
    required this.markMs,
    required this.widestMs,
    required this.palette,
  });

  /// From the best time to the slowest.
  final int spanMs;

  /// The marked lap's, from the best. Null when it wasn't timed here.
  final int? markMs;
  final int widestMs;
  final AppPalette palette;

  static const double _inset = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final double middle = size.height / 2;
    double x(int ms) => _inset + ms / widestMs * (size.width - 2 * _inset);
    void bar(double from, double to, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        from,
        middle - 4,
        to,
        middle + 4,
        const Radius.circular(4),
      ),
      Paint()..color = color,
    );
    bar(0, size.width, palette.quietFill);
    bar(x(0) - 4, x(spanMs) + 4, palette.accent.withValues(alpha: 0.55));
    if (markMs case final int ms) {
      final Offset at = Offset(x(ms), middle);
      canvas
        ..drawCircle(at, 8, Paint()..color = palette.surface)
        ..drawCircle(at, 6, Paint()..color = palette.ink);
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.spanMs != spanMs ||
      old.markMs != markMs ||
      old.widestMs != widestMs ||
      old.palette != palette;
}
