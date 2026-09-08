import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/score_drilldown.dart';
import '../../application/session_insights_providers.dart';
import '../session_delta_screen.dart';
import '../widgets/pace_gap_waterfall.dart';
import '../widgets/score_drilldown_view.dart';
import 'drilldown_common.dart';

/// The session's best clean lap against the driver's own benchmark, decomposed
/// into places.
///
/// The score alone says nothing actionable — it is one lap measured against one
/// number — so the whole job of this screen is to break that single gap into
/// somewhere to work on. The waterfall shows where the gap is; the ranked list
/// shows what it is made of.
class PaceDrilldown extends ConsumerWidget {
  const PaceDrilldown({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    // A null Pace is almost always a first visit, and the empty state says so
    // rather than comparing the driver against a track record, another driver
    // or a target time — none of which is a benchmark they agreed to.
    if (DrilldownEmptyState.covers(ScoreDrilldown.pace, summary)) {
      return DrilldownEmptyState(
        drilldown: ScoreDrilldown.pace,
        summary: summary,
      );
    }

    final double score = summary.scorePace!;
    final int? reference = summary.paceReferenceMs;
    final int? best = summary.bestLapMs;

    return ScoreDrilldownView(
      drilldown: ScoreDrilldown.pace,
      headline: DrilldownFormat.score(score),
      headlineTone: RlScoreChip.toneFor(context.palette, score),
      subtitle: switch ((reference, best)) {
        (final int reference, final int best) => _gapSentence(
          best - reference,
          strings,
        ),
        _ => null,
      },
      blocks: <Widget>[
        _Waterfall(summary: summary),
        _WhereTheGapIs(sessionId: sessionId, summary: summary),
      ],
      contextChip: switch (summary.paceReferenceSource) {
        // The scaled rung is a power-to-weight estimate, and Perseus calls the
        // exponent behind it its least defensible constant. It is labelled as
        // an estimate rather than presented as a measurement.
        PaceReferenceSource.personalBestScaled => strings.paceChipScaled,
        PaceReferenceSource.personalBestVehicle => strings.paceChipVehicle,
        null => null,
      },
    );
  }

  static String _gapSentence(int gapMs, AppStrings strings) {
    // Inside a hundredth of a second the two laps are the same lap, and a
    // "0.00s off" would read as a deficit nobody could act on.
    if (gapMs.abs() < 10) return strings.paceDrilldownLevel;
    final String delta = DrilldownFormat.seconds(gapMs, decimals: 1);
    return gapMs > 0
        ? strings.paceDrilldownOff(delta)
        : strings.paceDrilldownUnder(delta);
  }
}

class _Waterfall extends ConsumerWidget {
  const _Waterfall({required this.summary});

  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? reference = summary.paceReferenceMs;
    final int? best = summary.bestLapMs;
    final int? theoretical = summary.theoreticalBestMs;

    if (best == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PaceGapWaterfall(
          bars: <PaceGapBar>[
            if (reference case final int reference)
              PaceGapBar(
                label: strings.paceBarReference,
                milliseconds: reference,
                // Neutral: the benchmark is what everything else is signed
                // against, so it carries no verdict of its own.
                tone: palette.timerNeutral,
              ),
            PaceGapBar(
              label: strings.paceBarToday,
              milliseconds: best,
              // The delta hues, used for an actual delta: this bar is today's
              // lap measured against the benchmark above it.
              tone: switch (reference) {
                final int reference when best > reference =>
                  palette.timerBehind,
                final int _ => palette.timerAhead,
                null => palette.timerNeutral,
              },
              deltaLabel: switch (reference) {
                final int reference => DrilldownFormat.signedSeconds(
                  best - reference,
                  decimals: 1,
                ),
                null => null,
              },
            ),
            // Only two bars when the layout has no segments. A placeholder
            // third would draw a lap nobody has evidence for.
            if (theoretical case final int theoretical)
              PaceGapBar(
                label: strings.paceBarTheoretical,
                milliseconds: theoretical,
                tone: palette.timerAhead,
                deltaLabel: DrilldownFormat.signedSeconds(
                  theoretical - best,
                  decimals: 1,
                ),
              ),
          ],
          footnote: switch (summary.timeLeftOnTableMs) {
            final int gap when gap > 0 => strings.paceGapInHand(
              DrilldownFormat.seconds(gap, decimals: 1),
            ),
            _ => null,
          },
        ),
        if (theoretical == null)
          Text(
            strings.paceNoTheoretical,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
      ],
    );
  }
}

/// The three places the gap actually lives.
///
/// **Corners first where the layout has them, because a corner is coachable.**
/// "You are 4 mph down in T3" changes the next lap; "you are 0.2s down in
/// sector 2" is a diagnosis with no instruction attached. Segments are the
/// fallback for a layout with split lines and no corner geometry, and there
/// seconds are the only honest unit — a stretch of track has no apex speed.
class _WhereTheGapIs extends ConsumerWidget {
  const _WhereTheGapIs({required this.sessionId, required this.summary});

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final ApiSessionCorners? corners = ref
        .watch(sessionCornersProvider(sessionId))
        .valueOrNull;
    final ApiSessionOpportunities? opportunities = ref
        .watch(sessionOpportunitiesProvider(sessionId))
        .valueOrNull;

    void openOverlay({int? lap, required int? reference}) {
      if (reference == null) return;
      Navigator.of(context).push(
        SessionDeltaScreen.route(
          sessionId,
          lapNumber: lap,
          referenceLapNumber: reference,
        ),
      );
    }

    final List<DrilldownPlace> places =
        corners != null && corners.summaries.isNotEmpty
        ? <DrilldownPlace>[
            for (final ApiCornerSummary corner in corners.summaries.take(
              DrilldownPlaces.maxPlaces,
            ))
              DrilldownPlace(
                // Zero-based on the wire; drivers count corners from one.
                label: strings.cornerLabel(corner.cornerIndex + 1),
                magnitude: strings.cornerDeficit(
                  Speed.fromMph(corner.deficitMph).label(units, strings),
                ),
                // A low apex speed with an early brake point is a different
                // mistake from one with a late brake point, and only the
                // second is fixed by braking later — so the row carries the
                // brake point rather than leaving the speed to be guessed at.
                detail: _brakePoint(corner, units, strings),
                // The lap that set the best apex here, against whatever the
                // server calls this session's latest clean lap: the driver's
                // own good attempt at this corner, laid over their usual one.
                onTap: corner.bestLapNumber == null
                    ? null
                    : () => openOverlay(reference: corner.bestLapNumber),
              ),
          ]
        : <DrilldownPlace>[
            for (final ApiSegmentOpportunity segment
                in (opportunities?.opportunities ??
                        const <ApiSegmentOpportunity>[])
                    .take(DrilldownPlaces.maxPlaces))
              DrilldownPlace(
                label: strings.opportunitiesSegment(segment.segmentIndex + 1),
                magnitude: strings.opportunitiesAvailable(
                  DrilldownFormat.seconds(segment.lossMs),
                ),
                detail: switch (segment.bestLapNumber) {
                  final int lap => strings.opportunitiesBestOnLap(lap),
                  null => strings.opportunitiesBacking(segment.lapCount),
                },
                onTap: switch (segment.worstAgainstBest) {
                  final ({int lap, int reference}) pair => () => openOverlay(
                    lap: pair.lap,
                    reference: pair.reference,
                  ),
                  null when segment.bestLapNumber != null => () => openOverlay(
                    reference: segment.bestLapNumber,
                  ),
                  null => null,
                },
              ),
          ];

    return DrilldownPlaces(
      header: strings.paceWhereGapSection,
      emptyBody: strings.opportunitiesEmptyBody,
      places: places,
    );
  }

  static String? _brakePoint(
    ApiCornerSummary corner,
    UnitSystem units,
    AppStrings strings,
  ) {
    final double? median = corner.medianBrakePointM;
    if (median == null) return strings.cornerLapsMeasured(corner.lapCount);
    return '${strings.cornerBrakePoint} '
        '${Distance.fromMetres(median).lengthLabel(units, strings)}';
  }
}
