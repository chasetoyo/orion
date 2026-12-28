import 'dart:math' as math;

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
import '../../application/session_insights_providers.dart';
import 'drilldown_parts.dart';

/// The lap driven against the lap available: the best clean lap beside the sum
/// of the best time in every sector, and which sectors the difference is in.
class ExecutionDrilldown extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final int? best = summary.bestLapMs;
    final int? theoretical = summary.theoreticalBestMs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (best != null && theoretical != null)
          DrilldownSection(
            title: strings.scoreExecutionChart,
            child: Column(
              children: <Widget>[
                DrilldownFigureRow(
                  label: strings.scoreExecutionBestLap,
                  value: LapTime.fromMilliseconds(best).shortLabel,
                ),
                DrilldownFigureRow(
                  label: strings.scoreExecutionBestSectors,
                  // Timed apart from the lap, so the sum can land a hair over.
                  value: LapTime.fromMilliseconds(
                    math.min(best, theoretical),
                  ).shortLabel,
                ),
              ],
            ),
          ),
        _WhereItIsLost(sessionId: sessionId, facts: facts),
      ],
    );
  }
}

/// Each sector's best time against what the best lap did there, biggest first.
class _WhereItIsLost extends ConsumerWidget {
  const _WhereItIsLost({required this.sessionId, required this.facts});

  final String sessionId;
  final ScoreFacts facts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionOpportunities> ranking = ref.watch(
      sessionOpportunitiesProvider(sessionId),
    );
    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(sessionId))
        .valueOrNull;
    // Still loading, or no sector times to show: the two laps above stand on
    // their own.
    if (segments == null || (ranking.isLoading && !ranking.hasValue)) {
      return const SizedBox.shrink();
    }

    final int? bestLap = _bestLapNumber();
    final Map<int, int> bests = <int, int>{
      ..._quickest(segments),
      for (final ApiSegmentOpportunity o
          in ranking.valueOrNull?.opportunities ??
              const <ApiSegmentOpportunity>[])
        o.segmentIndex: o.bestMs,
    };
    final List<({String label, int gapMs})> rows =
        <({String label, int gapMs})>[
          for (final ApiLapSegment s in segments.segments)
            if (s.lapNumber == bestLap)
              (
                // Zero-based on the wire; drivers count sectors from one.
                label: strings.scoreLeastConsistentRow(s.segmentIndex + 1),
                gapMs: s.durationMs - bests[s.segmentIndex]!,
              ),
        ]..sort(
          (({String label, int gapMs}) a, ({String label, int gapMs}) b) =>
              b.gapMs.compareTo(a.gapMs),
        );

    return DrilldownSection(
      title: strings.scoreExecutionLost,
      child: rows.isEmpty
          ? DrilldownNote(
              message: segments.segments.isEmpty
                  ? strings.scoreLeastConsistentNoSplits
                  : strings.scoreLeastConsistentTooFew,
            )
          : _LossTable(rows: rows),
    );
  }

  /// The racing lap the summary's best time belongs to.
  int? _bestLapNumber() {
    int? number;
    int? fastest;
    for (final StoredLap lap in facts.racingLaps) {
      final int ms = lap.durationMs!;
      if (fastest == null || ms < fastest) {
        fastest = ms;
        number = lap.lapNumber;
      }
    }
    return number;
  }

  /// Each sector's best over the racing laps, for the ones the server's ranking
  /// leaves out. It can be empty when no sector has any time in it.
  Map<int, int> _quickest(ApiSessionSegments segments) {
    final Set<int> racing = <int>{
      for (final StoredLap lap in facts.racingLaps) lap.lapNumber,
    };
    final Map<int, int> out = <int, int>{};
    for (final ApiLapSegment s in segments.segments) {
      if (!racing.contains(s.lapNumber)) continue;
      out[s.segmentIndex] = math.min(
        s.durationMs,
        out[s.segmentIndex] ?? s.durationMs,
      );
    }
    return out;
  }
}

/// Sector, bar and time in columns every row shares, so the bars start and the
/// times end on one line.
class _LossTable extends StatelessWidget {
  const _LossTable({required this.rows});

  /// Biggest loss first.
  final List<({String label, int gapMs})> rows;

  static const double _barHeight = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    // From zero, so a bar twice as long is twice the time.
    final int most = rows.first.gapMs;
    final BorderSide rule = BorderSide(color: palette.hairline);

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(horizontalInside: rule, bottom: rule),
      columnWidths: const <int, TableColumnWidth>{
        0: IntrinsicColumnWidth(),
        1: FlexColumnWidth(),
        2: IntrinsicColumnWidth(),
      },
      children: <TableRow>[
        for (final ({String label, int gapMs}) row in rows)
          TableRow(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: DrilldownText.rowPad,
                ),
                child: Text(row.label, style: context.typography.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: row.gapMs <= 0 ? 0 : row.gapMs / most,
                  child: SizedBox(
                    height: _barHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(AppRadii.xs),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                row.gapMs <= 0
                    ? strings.scoreExecutionNoneLost
                    : strings.scoreSignedSeconds(
                        ScoreNotes.signedSeconds(row.gapMs),
                      ),
                textAlign: TextAlign.end,
                style: AppTypography.numeric(
                  size: 18,
                  color: row.gapMs <= 0 ? palette.inkMuted : palette.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
