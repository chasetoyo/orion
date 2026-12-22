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
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/score_facts.dart';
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
    final int? best = summary.bestLapMs;
    final int? theoretical = summary.theoreticalBestMs;
    // A score without both halves has nothing to draw; the headline already
    // carries the reason.
    if (best == null || theoretical == null || best <= theoretical) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _GapBars(bestMs: best, theoreticalMs: theoretical),
        _WhereItIsLost(sessionId: sessionId, facts: facts, bestMs: best),
      ],
    );
  }
}

class _GapBars extends StatelessWidget {
  const _GapBars({required this.bestMs, required this.theoreticalMs});

  final int bestMs;
  final int theoreticalMs;

  static const double _barHeight = AppSpacing.lg + AppSpacing.xxs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int gap = bestMs - theoreticalMs;
    // A zero-based axis would make two laps a second apart look identical, so
    // it starts just under the faster one.
    final double axisStart = theoreticalMs - gap * 0.35;
    final double span = bestMs + gap * 0.2 - axisStart;
    double at(int ms) => (ms - axisStart) / span;

    Widget label(String text, int ms) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          text,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        Text(
          LapTime.fromMilliseconds(ms).shortLabel,
          style: AppTypography.numeric(
            size: 16,
            color: palette.ink,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );

    return DrilldownSection(
      title: strings.scoreExecutionChart,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double width = box.maxWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              label(strings.scoreExecutionBestSectors, theoreticalMs),
              const SizedBox(height: AppSpacing.xs),
              Container(
                width: width * at(theoreticalMs),
                height: _barHeight,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.xs),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              label(strings.scoreExecutionBestLap, bestMs),
              const SizedBox(height: AppSpacing.xs),
              Stack(
                children: <Widget>[
                  Container(
                    width: width * at(bestMs),
                    height: _barHeight,
                    alignment: AlignmentDirectional.centerEnd,
                    decoration: BoxDecoration(
                      color: palette.accent.withValues(alpha: 0.18),
                      border: Border.all(color: palette.accent),
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.xs),
                      ),
                    ),
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.sm,
                    ),
                    child: Text(
                      strings.scoreSignedSeconds(
                        (gap / 1000).toStringAsFixed(2),
                      ),
                      style: AppTypography.numeric(
                        size: 12,
                        color: palette.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    width: width * at(theoreticalMs),
                    height: _barHeight,
                    decoration: BoxDecoration(
                      color: palette.ink,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.xs),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Each sector's best time against what the best lap did there, biggest first.
class _WhereItIsLost extends ConsumerWidget {
  const _WhereItIsLost({
    required this.sessionId,
    required this.facts,
    required this.bestMs,
  });

  final String sessionId;
  final ScoreFacts facts;
  final int bestMs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ApiSessionOpportunities? sectors = ref
        .watch(sessionOpportunitiesProvider(sessionId))
        .valueOrNull;
    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(sessionId))
        .valueOrNull;
    // Either still loading or failed: the bars above stand on their own.
    if (sectors == null || segments == null) return const SizedBox.shrink();

    final int? bestLap = _bestLapNumber();
    if (bestLap == null) return const SizedBox.shrink();

    final List<({ApiSegmentOpportunity sector, int gapMs})> rows =
        <({ApiSegmentOpportunity sector, int gapMs})>[
          for (final ApiSegmentOpportunity o in sectors.opportunities)
            if (_driven(segments, bestLap, o.segmentIndex) case final int ms)
              (sector: o, gapMs: ms - o.bestMs),
        ]..sort(
          (
            ({ApiSegmentOpportunity sector, int gapMs}) a,
            ({ApiSegmentOpportunity sector, int gapMs}) b,
          ) => b.gapMs.compareTo(a.gapMs),
        );
    if (rows.isEmpty) return const SizedBox.shrink();

    final int count = sectors.cleanLapCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrilldownSection(
          title: strings.scoreExecutionLost,
          child: Column(
            children: <Widget>[
              for (final ({ApiSegmentOpportunity sector, int gapMs}) r in rows)
                DrilldownFigureRow(
                  // Zero-based on the wire; drivers count sectors from one.
                  label: strings.scoreLeastConsistentRow(
                    r.sector.segmentIndex + 1,
                  ),
                  aside: r.sector.bestLapNumber == null
                      ? null
                      : strings.scoreExecutionRowBest(
                          LapTime.fromMilliseconds(r.sector.bestMs).shortLabel,
                          r.sector.bestLapNumber!,
                        ),
                  value: r.gapMs <= 0
                      ? strings.scoreExecutionOnBest
                      : '+${(r.gapMs / 1000).toStringAsFixed(2)}s',
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          switch (sectors.segmentSource) {
            SegmentSource.corners => strings.scoreExecutionBasisCorners(count),
            _ => strings.scoreExecutionBasisSplits(count),
          },
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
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

  static int? _driven(ApiSessionSegments segments, int lap, int index) {
    for (final ApiLapSegment s in segments.segments) {
      if (s.lapNumber == lap && s.segmentIndex == index) return s.durationMs;
    }
    return null;
  }
}
