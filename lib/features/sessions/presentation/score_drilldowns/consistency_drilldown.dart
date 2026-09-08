import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_lap_strip.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_drilldown.dart';
import '../../application/session_insights_providers.dart';
import '../../application/sessions_providers.dart';
import '../session_delta_screen.dart';
import '../widgets/lap_quality_sheet.dart';
import '../widgets/score_drilldown_view.dart';
import 'drilldown_common.dart';

/// How repeatable the clean laps were, drawn as the spread the number came
/// from.
///
/// The highest-value chart in the set, because "7.1" carries no units and
/// "your laps land within ±0.42s" does. Every lap is a dot at its real time,
/// **including the excluded ones** — hiding them makes the classifier look
/// arbitrary and invites "why does it say 9 laps when I did 12", where showing
/// them hollow makes it look careful.
class ConsistencyDrilldown extends ConsumerWidget {
  const ConsistencyDrilldown({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    if (DrilldownEmptyState.covers(ScoreDrilldown.consistency, summary)) {
      return DrilldownEmptyState(
        drilldown: ScoreDrilldown.consistency,
        summary: summary,
      );
    }

    final double score = summary.scoreConsistency!;
    final List<StoredLap> laps =
        ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
        const <StoredLap>[];
    final AsyncValue<ApiSessionOpportunities> opportunities = ref.watch(
      sessionOpportunitiesProvider(sessionId),
    );

    final int? spreadMs = summary.consistencySpreadMs;
    final int? medianMs = _medianCleanLapMs(laps);

    return ScoreDrilldownView(
      drilldown: ScoreDrilldown.consistency,
      headline: DrilldownFormat.score(score),
      headlineTone: RlScoreChip.toneFor(context.palette, score),
      subtitle: switch ((spreadMs, medianMs)) {
        (final int spread, final int median) =>
          strings.consistencySpreadSummary(
            DrilldownFormat.seconds(spread),
            LapTime.fromMilliseconds(median).shortLabel,
          ),
        // The spread is the sentence; without it there is nothing honest to
        // put here, and the notice under the chart says why.
        _ => null,
      },
      blocks: <Widget>[
        if (spreadMs == null)
          DrilldownComponentMissing(
            message: strings.consistencySpreadUnrecorded,
          ),
        _LapStrip(
          sessionId: sessionId,
          laps: laps,
          spreadMs: spreadMs,
          medianMs: medianMs,
        ),
        _HardestToRepeat(
          sessionId: sessionId,
          opportunities: opportunities.valueOrNull,
        ),
      ],
      contextChip: switch ((summary.cleanLapCount, summary.lapCount)) {
        (final int clean, final int total) => strings.consistencyChipLaps(
          clean,
          total,
        ),
        (final int clean, null) => strings.consistencyChipCleanOnly(clean),
        _ => null,
      },
    );
  }

  /// The centre of the band, taken over the same laps the score was.
  ///
  /// **A plot axis, not a score input.** Perseus computes the spread; this is
  /// only where to draw the line that spread is measured around, and it is a
  /// median rather than a mean for the same reason the statistic behind the
  /// score is — one traffic lap must not move it. Null when no lap is both
  /// clean and closed, in which case the band is left off entirely.
  static int? _medianCleanLapMs(List<StoredLap> laps) {
    final List<int> durations = <int>[
      for (final StoredLap lap in laps)
        if (lap.quality.isClean && lap.durationMs != null) lap.durationMs!,
    ]..sort();
    if (durations.isEmpty) return null;
    final int middle = durations.length ~/ 2;
    return durations.length.isOdd
        ? durations[middle]
        : (durations[middle - 1] + durations[middle]) ~/ 2;
  }
}

class _LapStrip extends StatelessWidget {
  const _LapStrip({
    required this.sessionId,
    required this.laps,
    required this.spreadMs,
    required this.medianMs,
  });

  final String sessionId;
  final List<StoredLap> laps;
  final int? spreadMs;
  final int? medianMs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<StoredLap> closed = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.durationMs != null) lap,
    ];
    if (closed.isEmpty) return const SizedBox.shrink();

    // Green marks the quickest *clean* lap. A quicker excluded lap is not the
    // lap to beat — that is the whole reason it was excluded.
    StoredLap? best;
    for (final StoredLap lap in closed) {
      if (!lap.quality.isClean) continue;
      if (best == null || lap.durationMs! < best.durationMs!) best = lap;
    }

    return RlLapStrip(
      points: <RlLapStripPoint>[
        for (final StoredLap lap in closed)
          RlLapStripPoint(
            lapNumber: lap.lapNumber,
            durationMs: lap.durationMs!,
            isClean: lap.quality.isClean,
            isBest: lap.id == best?.id,
          ),
      ],
      medianMs: spreadMs == null ? null : medianMs,
      bandMs: spreadMs,
      bandLabel: switch (spreadMs) {
        final int spread => strings.consistencyBandLabel(
          DrilldownFormat.seconds(spread),
        ),
        null => null,
      },
      onTapLap: (int lapNumber) {
        final StoredLap lap = closed.firstWhere(
          (StoredLap l) => l.lapNumber == lapNumber,
        );
        // Only an excluded lap has anything to say here. A clean lap's dot is
        // already fully described by where it sits.
        if (!lap.quality.isClean) showLapQualitySheet(context, lap);
      },
    );
  }
}

/// The segments the driver cannot repeat, ranked by how much they swing.
///
/// **A different order from the Pace screen, over the same array.** `loss_ms`
/// asks how much time is available in a segment; `spread_ms` asks how reliably
/// it is driven at all. A segment can be repeatable and slow, or quick on its
/// day and wildly variable, and the two want different practice.
class _HardestToRepeat extends StatelessWidget {
  const _HardestToRepeat({
    required this.sessionId,
    required this.opportunities,
  });

  final String sessionId;
  final ApiSessionOpportunities? opportunities;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<ApiSegmentOpportunity> ranked =
        opportunities?.bySpread ?? const <ApiSegmentOpportunity>[];

    return DrilldownPlaces(
      header: strings.consistencyRepeatSection,
      emptyBody: strings.opportunitiesEmptyBody,
      places: <DrilldownPlace>[
        for (final ApiSegmentOpportunity segment in ranked.take(
          DrilldownPlaces.maxPlaces,
        ))
          DrilldownPlace(
            // Segment indices are zero-based on the wire; a driver counts
            // from one.
            label: strings.opportunitiesSegment(segment.segmentIndex + 1),
            magnitude: strings.consistencySwing(
              DrilldownFormat.seconds(segment.spreadMs!),
            ),
            detail: switch (segment.worstAgainstBest) {
              final ({int lap, int reference}) pair =>
                strings.consistencyLapRange(pair.lap, pair.reference),
              null => strings.opportunitiesBacking(segment.lapCount),
            },
            // The driver's own two attempts at the same stretch, overlaid.
            // The most direct way to show what they did differently — and
            // null when the two ends are the same lap, since a lap laid over
            // itself draws a flat line.
            onTap: switch (segment.worstAgainstBest) {
              final ({int lap, int reference}) pair =>
                () => Navigator.of(context).push(
                  SessionDeltaScreen.route(
                    sessionId,
                    lapNumber: pair.lap,
                    referenceLapNumber: pair.reference,
                  ),
                ),
              null => null,
            },
          ),
      ],
    );
  }
}
