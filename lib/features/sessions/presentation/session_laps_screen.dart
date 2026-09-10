import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/lap_analysis.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'session_delta_screen.dart';
import 'widgets/lap_comparison_sheet.dart';
import 'widgets/lap_quality_sheet.dart';
import 'widgets/lap_splits_table.dart';

/// Every lap of one session, segment by segment.
///
/// Reached from the summary's lap chart, which is the same set of times cut
/// down to what fits under a scorecard. What this screen adds is the detail
/// that chart has no room for: where inside the lap each time was spent, which
/// segments are records, the ideal those records add up to, and a way to put
/// two laps on the same map.
///
/// **It is not a second Consistency or Improvement.** Those two answer whether
/// the laps clustered and whether they trended; neither says anything about
/// one lap's shape. This screen never draws a trend line or a spread band —
/// their charts stay theirs.
class SessionLapsScreen extends ConsumerWidget {
  const SessionLapsScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionLapsScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<List<StoredLap>> laps = ref.watch(
      sessionLapsProvider(sessionId),
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.lapsTitle, showBackButton: true),
      body: laps.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (List<StoredLap> value) => value.isEmpty
            ? RlEmptyState(
                icon: Icons.route_outlined,
                title: strings.errorNotFound,
                message: strings.sessionsEmptyBody,
              )
            : _Body(sessionId: sessionId, laps: value),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.sessionId, required this.laps});

  final String sessionId;
  final List<StoredLap> laps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    // The lap times are already local; the matrix is a request. It fills the
    // segment columns in when it lands rather than holding the times behind a
    // spinner, the same way the segments screen treats it.
    final AsyncValue<ApiSessionSegments> segments = ref.watch(
      sessionSegmentsProvider(sessionId),
    );
    final ApiSessionSegments? matrix = segments.valueOrNull;

    final List<StoredLap> ordered = <StoredLap>[...laps]
      ..sort((StoredLap a, StoredLap b) => a.lapNumber.compareTo(b.lapNumber));
    final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(ordered);
    final LapTime? reference = bestWorst.best?.duration;

    final int segmentCount = matrix?.segmentCount ?? 0;
    final Map<int, List<ApiLapSegment>> byLap =
        matrix?.byLap ?? const <int, List<ApiLapSegment>>{};
    final Set<int> countedLaps = <int>{
      for (final StoredLap lap in ordered)
        if (lap.quality.isClean && lap.isClosed && !lap.isOutLap) lap.lapNumber,
    };
    final List<int?> bestSegmentMs = _bestPerSegment(
      byLap: byLap,
      segmentCount: segmentCount,
      countedLaps: countedLaps,
    );

    final List<LapSplitRow> rows = <LapSplitRow>[
      for (final StoredLap lap in ordered)
        LapSplitRow(
          label: lap.isOutLap
              ? strings.sessionSummaryOutLapShort
              : '${lap.lapNumber}',
          lapNumber: lap.lapNumber,
          total: lap.duration,
          segmentMs: _cellsFor(byLap[lap.lapNumber], segmentCount),
          // An out lap covers pit exit to the start line, not a circuit, so
          // there is nothing it can honestly be behind by.
          delta:
              lap.isOutLap || lap.id == bestWorst.best?.id || reference == null
              ? null
              : lap.duration?.deltaLabel(reference),
          isBest: lap.id == bestWorst.best?.id,
          isWorst: lap.id == bestWorst.worst?.id,
          isClean: lap.quality.isClean,
        ),
      if (_idealRow(strings, bestSegmentMs) case final LapSplitRow ideal) ideal,
    ];

    final List<int> comparable = countedLaps.toList()..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        // The one thing that can only be started here: the delta screen picks
        // its own reference but never asks which lap is being examined.
        if (comparable.length >= 2)
          _CompareRow(sessionId: sessionId, lapNumbers: comparable),
        RlSectionHeader(label: strings.lapsSplitsSection),
        ..._segmentsNotice(context, segments),
        if (segmentCount > 0) ...<Widget>[
          Text(
            strings.lapsSplitsHint,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        LapSplitsTable(
          rows: rows,
          segmentCount: segmentCount,
          bestSegmentMs: bestSegmentMs,
          onTapLap: (int lapNumber) => _openLap(context, ordered, lapNumber),
        ),
        if (matrix?.segmentSource == SegmentSource.corners) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(
            strings.opportunitiesSourceCorners,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkFaint,
            ),
          ),
        ],
      ],
    );
  }

  /// Why there are no segment columns, when there aren't any.
  ///
  /// A track with no split lines and no corners is the common case across the
  /// seeded catalog, and it is a property of the layout rather than a failure.
  /// A request that actually failed says so in its own words instead, so the
  /// two never get confused for each other.
  List<Widget> _segmentsNotice(
    BuildContext context,
    AsyncValue<ApiSessionSegments> segments,
  ) {
    final AppStrings strings = context.strings;

    return switch (segments) {
      AsyncError<ApiSessionSegments>(:final Object error) => <Widget>[
        RlNotice(
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      AsyncData<ApiSessionSegments>(value: final ApiSessionSegments matrix)
          when matrix.isEmpty =>
        <Widget>[
          RlNotice(message: strings.segmentsEmptyBody, tone: RlNoticeTone.info),
          const SizedBox(height: AppSpacing.md),
        ],
      _ => const <Widget>[],
    };
  }

  void _openLap(BuildContext context, List<StoredLap> laps, int lapNumber) {
    final StoredLap lap = laps.firstWhere(
      (StoredLap l) => l.lapNumber == lapNumber,
    );
    if (!lap.quality.isClean) {
      showLapQualitySheet(context, lap);
    } else if (lap.isClosed) {
      Navigator.of(context).push(
        LapPlaybackScreen.route(sessionId: sessionId, lapNumber: lapNumber),
      );
    }
  }

  /// This lap's time in each segment column, padded out where the matrix has
  /// no row for it.
  static List<int?> _cellsFor(List<ApiLapSegment>? lap, int segmentCount) {
    if (lap == null || segmentCount == 0) {
      return List<int?>.filled(segmentCount, null);
    }
    final Map<int, int> byIndex = <int, int>{
      for (final ApiLapSegment segment in lap)
        segment.segmentIndex: segment.durationMs,
    };
    return <int?>[for (int i = 0; i < segmentCount; i++) byIndex[i]];
  }

  /// The quickest time through each segment, over the clean laps only.
  ///
  /// The same population Perseus sums for its theoretical best, so the ideal
  /// row here and the number on the segments screen are the same lap rather
  /// than two nearly-identical ones. A quicker pass on a lap the classifier
  /// threw out is not a record: it was thrown out because the time did not
  /// describe the driving.
  static List<int?> _bestPerSegment({
    required Map<int, List<ApiLapSegment>> byLap,
    required int segmentCount,
    required Set<int> countedLaps,
  }) {
    final List<int?> best = List<int?>.filled(segmentCount, null);
    for (final MapEntry<int, List<ApiLapSegment>> entry in byLap.entries) {
      if (!countedLaps.contains(entry.key)) continue;
      for (final ApiLapSegment segment in entry.value) {
        if (segment.segmentIndex >= segmentCount) continue;
        final int? current = best[segment.segmentIndex];
        if (current == null || segment.durationMs < current) {
          best[segment.segmentIndex] = segment.durationMs;
        }
      }
    }
    return best;
  }

  /// The lap the driver had in them: every record strung together.
  ///
  /// Only drawn when every segment has one. A total missing a segment would be
  /// quicker than any lap actually driven for the wrong reason, and a driver
  /// reading it as a target would be chasing a number that is short of a
  /// stretch of track.
  static LapSplitRow? _idealRow(AppStrings strings, List<int?> bestSegmentMs) {
    if (bestSegmentMs.isEmpty) return null;
    int total = 0;
    for (final int? ms in bestSegmentMs) {
      if (ms == null) return null;
      total += ms;
    }
    return LapSplitRow(
      label: strings.lapsSplitsIdeal,
      total: LapTime.fromMilliseconds(total),
      segmentMs: bestSegmentMs,
      isIdeal: true,
    );
  }
}

/// Opens the two-lap picker, then the map it feeds.
class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.sessionId, required this.lapNumbers});

  final String sessionId;

  /// Clean, closed racing laps, ascending. At least two.
  final List<int> lapNumbers;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlListRow(
      label: strings.lapsCompareAction,
      subtitle: strings.lapsCompareDetail,
      icon: Icons.compare_arrows_rounded,
      onTap: () => _compare(context),
    );
  }

  Future<void> _compare(BuildContext context) async {
    // The last lap driven against the one before it: a driver who has just
    // come off track is asking about the driving that just happened, and the
    // picker is one flick away from any other pair.
    final int lap = lapNumbers.last;
    final int reference = lapNumbers[lapNumbers.length - 2];

    final NavigatorState navigator = Navigator.of(context);
    final ({int lap, int reference})? pair = await showLapComparisonSheet(
      context: context,
      lapNumbers: lapNumbers,
      initialLap: lap,
      initialReference: reference,
    );
    if (pair == null) return;

    navigator.push(
      SessionDeltaScreen.route(
        sessionId,
        lapNumber: pair.lap,
        referenceLapNumber: pair.reference,
      ),
    );
  }
}
