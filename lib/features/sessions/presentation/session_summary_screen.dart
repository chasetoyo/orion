import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_lap_bar_chart.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_stat_tile.dart';
import '../../lap_timer/presentation/widgets/session_type_display.dart';
import '../../settings/application/units_controller.dart';
import '../application/lap_analysis.dart';
import '../application/session_export_controller.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'widgets/analysis_menu_sheet.dart';
import 'widgets/free_drive_card.dart';
import 'widgets/lap_quality_sheet.dart';
import 'widgets/session_scores.dart';

/// The gap between Statistics and Laps, and nothing else. Smaller than
/// `RlSectionHeader`'s own default top inset, which is sized for a sheet's
/// looser rhythm rather than three sections stacked on one scroll view; the
/// Laps header below overrides that default so this is the only source of
/// the gap, not one of two stacking together.
const double _sectionGap = AppSpacing.lg;

/// The gap between Scores and Statistics specifically — smaller again, since
/// the breakdown grid's own chips already end in a card's worth of padding
/// and a second full [_sectionGap] on top of that reads as more air than the
/// other two sections carry between them.
const double _scoresToStatsGap = AppSpacing.sm;

/// A session's scored summary and lap list.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionSummaryScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    // Watched for its side effect — it fills in a summary the background sync
    // hasn't reached, and keeps asking while the server is still computing
    // one. Its failure is carried in the value rather than thrown, because a
    // `202` is a state and only a transport failure is an error.
    final AsyncValue<SessionSummaryFetch> fetch = ref.watch(
      sessionSummaryFetchProvider(sessionId),
    );
    final AppFailure? fetchFailure = fetch.valueOrNull?.failure;
    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(sessionId),
    );
    final StoredSession? value = session.valueOrNull;
    final AsyncValue<StoredSession?> combined = fetchFailure != null
        ? AsyncError<StoredSession?>(fetchFailure, StackTrace.current)
        : session;

    // The list's card projection is cached for every session, so a summary is
    // usually already attached by the time this screen builds — and it is not
    // the one this screen renders. Drawing a scorecard from it would flash a
    // panel with four blank sub-scores and no theoretical best before the real
    // thing lands a moment later, which reads as a session missing data rather
    // than one still loading.
    final bool awaitingDetail =
        fetch.isLoading && !(value?.summary?.isDetailed ?? false);

    return RlScaffold(
      appBar: RlAppBar(
        title: value?.trackName ?? strings.sessionsUnknownTrack,
        eyebrow: value?.configName,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const Icon(Icons.insights_outlined, size: 20),
            semanticLabel: strings.analysisMenuAction,
            onPressed: () =>
                showAnalysisMenuSheet(context: context, sessionId: sessionId),
          ),
          // Only once the session has resolved: exporting needs its name and
          // start time for the file name, and a button that works before the
          // screen has loaded produces a file called "session".
          if (value != null)
            _ExportAction(sessionId: sessionId, session: value),
        ],
      ),
      body: switch (combined) {
        AsyncLoading<StoredSession?>() => const SizedBox.shrink(),
        _ when awaitingDetail => const SizedBox.shrink(),
        // A session deleted on another device 404s here, and reads as
        // "couldn't find it" rather than as something having gone wrong.
        AsyncError<StoredSession?>(:final Object error) => RlEmptyState(
          icon: Icons.timer_outlined,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        _ when value == null => RlEmptyState(
          icon: Icons.timer_outlined,
          title: strings.errorNotFound,
          message: strings.sessionsEmptyBody,
        ),
        _ => _SummaryBody(sessionId: sessionId, session: value),
      },
    );
  }
}

/// The app-bar export button, and the spinner it becomes while working.
class _ExportAction extends ConsumerWidget {
  const _ExportAction({required this.sessionId, required this.session});

  final String sessionId;
  final StoredSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionExportState export = ref.watch(
      sessionExportControllerProvider(sessionId),
    );

    if (export.isExporting) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    return Builder(
      // Its own context, so the rect measured below is this button's box
      // rather than the whole app bar's.
      builder: (BuildContext buttonContext) => RlIconButton(
        icon: const Icon(Icons.ios_share_rounded, size: 20),
        semanticLabel: strings.sessionExportAction,
        onPressed: () => ref
            .read(sessionExportControllerProvider(sessionId).notifier)
            .export(
              trackName: session.trackName,
              startedAt: session.startedAt,
              originRect: _anchorOf(buttonContext),
            ),
      ),
    );
  }

  /// The button's bounds in global coordinates, for the iPad share popover.
  ///
  /// Null when the element has already gone — the export still runs, and only
  /// iPad cares.
  static Rect? _anchorOf(BuildContext context) {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({required this.sessionId, required this.session});

  final String sessionId;
  final StoredSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final AsyncValue<List<StoredLap>> laps = ref.watch(
      sessionLapsProvider(sessionId),
    );

    final SessionExportState export = ref.watch(
      sessionExportControllerProvider(sessionId),
    );

    final StoredSessionSummary? summary = session.summary;

    return CustomScrollView(
      slivers: <Widget>[
        // Inline, next to what produced it — the export button is in the bar
        // directly above this.
        if (export.failure != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.lg,
                AppSpacing.gutter,
                0,
              ),
              child: RlNotice(message: strings.sessionExportFailed),
            ),
          ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.lg,
              AppSpacing.gutter,
              0,
            ),
            child: switch (summary) {
              null => _Unscored(session: session),
              // The free drive branch comes first and is decided by the
              // server's own `no_laps` reason rather than by the session type:
              // the reason is what the scorer actually concluded, and a
              // session recorded before the type column existed still has one.
              final StoredSessionSummary s when s.isFreeDrive => FreeDriveCard(
                summary: s,
                units: units,
                wallClock: _wallClockOf(session),
              ),
              final StoredSessionSummary s => _ScoredSummary(
                sessionId: sessionId,
                summary: s,
                units: units,
              ),
            },
          ),
        ),

        const SliverPadding(padding: EdgeInsets.only(top: _sectionGap)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          sliver: SliverToBoxAdapter(
            child: RlSectionHeader(
              label: strings.sessionSummaryLapsSection,
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            ),
          ),
        ),

        ...laps.when(
          loading: () => const <Widget>[SliverToBoxAdapter(child: SizedBox())],
          error: (Object error, StackTrace _) => <Widget>[
            SliverToBoxAdapter(
              child: RlEmptyState(
                icon: Icons.route_outlined,
                title: strings.errorTitle,
                message: strings.errorUnknown,
              ),
            ),
          ],
          data: (List<StoredLap> value) =>
              _lapSlivers(context: context, laps: value),
        ),

        const SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.xl)),
      ],
    );
  }

  /// Wall-clock length, for the free-drive card. `totalTimeMs` sums lap
  /// durations and is therefore zero on a drive that never crossed a line, so
  /// the only honest duration is the one the session itself carries.
  static Duration? _wallClockOf(StoredSession session) {
    final DateTime? start = session.startedAt;
    final DateTime? end = session.endedAt;
    if (start == null || end == null) return null;
    final Duration elapsed = end.difference(start);
    return elapsed.isNegative ? null : elapsed;
  }

  List<Widget> _lapSlivers({
    required BuildContext context,
    required List<StoredLap> laps,
  }) {
    if (laps.isEmpty) {
      final AppStrings strings = context.strings;
      return <Widget>[
        SliverToBoxAdapter(
          child: RlEmptyState(
            icon: Icons.route_outlined,
            title: strings.errorNotFound,
            message: strings.sessionsEmptyBody,
          ),
        ),
      ];
    }

    final AppStrings strings = context.strings;
    final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(laps);

    void onTapLap(int lapNumber) {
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

    return <Widget>[
      // No top inset here — the Laps header above already ends in its own
      // bottom spacing, matching the Statistics header's gap to its grid
      // rather than stacking another one on top of it.
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        sliver: SliverToBoxAdapter(
          child: RlCard(
            child: RlLapBarChart(
              bars: <RlLapBar>[
                for (final StoredLap lap in laps)
                  RlLapBar(
                    lapNumber: lap.lapNumber,
                    label: lap.isOutLap
                        ? strings.sessionSummaryOutLapShort
                        : '${lap.lapNumber}',
                    duration: lap.duration,
                    isBest: lap.id == bestWorst.best?.id,
                    isWorst: lap.id == bestWorst.worst?.id,
                    isClean: lap.quality.isClean,
                    isOutLap: lap.isOutLap,
                  ),
              ],
              onTapLap: onTapLap,
            ),
          ),
        ),
      ),
    ];
  }
}

/// Why there is no score, told apart.
///
/// **"Scoring in progress" is only true of a circuit session.** Perseus
/// computes summaries asynchronously, so a circuit session with none yet is
/// genuinely still being worked on and "check back shortly" is honest. Nothing
/// will ever score a free drive — there are no laps to score — and telling
/// that driver to wait is an empty state that never resolves, for a session
/// that is not broken. The discipline is the only thing that separates the
/// two, which is why it had to be known client-side at all.
///
/// The third case is a circuit session whose analysis has failed its way
/// through every attempt the sweeper allows. It is rare by design — the
/// pipeline degrades rather than fails, so reaching here means infrastructure
/// rather than a drive nothing could be said about — and it still offers no
/// button, because recovery is entirely server-side and there is no retry
/// endpoint to point one at. All it does is stop saying "shortly" about
/// something nothing is working on any more.
class _Unscored extends StatelessWidget {
  const _Unscored({required this.session});

  final StoredSession session;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionType? type = session.sessionType;

    if (type == null || type.timesLaps) {
      return RlEmptyState(
        icon: session.analysisStalled
            ? Icons.report_gmailerrorred_rounded
            : Icons.hourglass_top_rounded,
        title: session.analysisStalled
            ? strings.sessionSummaryScoringStalledTitle
            : strings.sessionSummaryScoringTitle,
        message: session.analysisStalled
            ? strings.sessionSummaryScoringStalledBody
            : strings.sessionSummaryScoringBody,
      );
    }

    return RlEmptyState(
      icon: type.icon,
      title: strings.sessionSummaryUnscoredTitle,
      message: strings.sessionSummaryUnscoredBody(type.phrase(strings)),
    );
  }
}

/// A scored circuit session, in the order the data earns.
///
/// The scores describe the session; theoretical best and where the time
/// actually went have their own dedicated views — the pace drilldown and the
/// segments screen — both reachable from the insights button, rather than
/// repeating here.
class _ScoredSummary extends StatelessWidget {
  const _ScoredSummary({
    required this.sessionId,
    required this.summary,
    required this.units,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SessionScores(sessionId: sessionId, summary: summary),
        const SizedBox(height: _scoresToStatsGap),
        RlSectionHeader(
          label: strings.sessionSummaryStatisticsSection,
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: 1.7,
          children: <Widget>[
            RlStatTile(
              icon: Icons.emoji_events_outlined,
              value: summary.bestLap?.shortLabel ?? '—',
              label: strings.sessionSummaryBestLap,
              subLabel: switch ((summary.bestLap, summary.avgLap)) {
                (final LapTime best, final LapTime avg) => best.deltaLabel(avg),
                _ => null,
              },
            ),
            RlStatTile(
              icon: Icons.timelapse_outlined,
              value: summary.avgLap?.shortLabel ?? '—',
              label: strings.sessionSummaryAvgLap,
            ),
            RlStatTile(
              icon: Icons.speed_outlined,
              value: switch (summary.topSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              label: strings.sessionSummaryTopSpeed,
            ),
            RlStatTile(
              icon: Icons.flag_outlined,
              value: '${summary.lapCount ?? '—'}',
              label: strings.sessionSummaryLapCount,
            ),
            RlStatTile(
              icon: Icons.timer_outlined,
              value: summary.totalTime?.shortLabel ?? '—',
              label: strings.sessionSummaryTotalTime,
            ),
            RlStatTile(
              icon: Icons.route_outlined,
              value: switch (summary.totalDistanceM) {
                final double metres => Distance.fromMetres(
                  metres,
                ).lengthLabel(units, strings),
                null => '—',
              },
              label: strings.sessionSummaryTotalDistance,
            ),
          ],
        ),
      ],
    );
  }
}
