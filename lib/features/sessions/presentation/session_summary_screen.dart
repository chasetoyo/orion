import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_stat_tile.dart';
import '../../lap_timer/presentation/widgets/session_type_display.dart';
import '../../settings/application/units_controller.dart';
import '../application/lap_analysis.dart';
import '../application/session_export_controller.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'session_segments_screen.dart';
import 'widgets/analysis_menu_sheet.dart';
import 'widgets/free_drive_card.dart';
import 'widgets/lap_quality_sheet.dart';
import 'widgets/opportunities_section.dart';
import 'widgets/session_scores.dart';
import 'widgets/theoretical_best_card.dart';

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
        AsyncError<StoredSession?>() => RlEmptyState(
          icon: Icons.timer_outlined,
          title: strings.errorTitle,
          message: strings.errorUnknown,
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
    final AsyncValue<LapTime?> optimalLap = ref.watch(
      sessionOptimalLapProvider(sessionId),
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

        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          sliver: SliverToBoxAdapter(
            child: RlSectionHeader(label: strings.sessionSummaryLapsSection),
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
          data: (List<StoredLap> value) => _lapSlivers(
            context: context,
            laps: value,
            optimalLap: optimalLap.valueOrNull,
          ),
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
    required LapTime? optimalLap,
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

    final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(laps);
    final int itemCount = laps.length + (optimalLap != null ? 1 : 0);

    return <Widget>[
      SliverList.separated(
        itemCount: itemCount,
        separatorBuilder: (BuildContext context, int _) => Divider(
          height: 1,
          indent: AppSpacing.gutter,
          endIndent: AppSpacing.gutter,
          color: context.palette.hairline,
        ),
        itemBuilder: (BuildContext context, int index) {
          if (index == laps.length) {
            return _OptimalLapRow(optimalLap: optimalLap!);
          }
          final StoredLap lap = laps[index];
          return _LapRow(
            lap: lap,
            isBest: lap.id == bestWorst.best?.id,
            isWorst: lap.id == bestWorst.worst?.id,
            best: bestWorst.best,
            onTap: lap.isClosed
                ? () => Navigator.of(context).push(
                    LapPlaybackScreen.route(
                      sessionId: sessionId,
                      lapNumber: lap.lapNumber,
                    ),
                  )
                : null,
          );
        },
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
class _Unscored extends StatelessWidget {
  const _Unscored({required this.session});

  final StoredSession session;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionType? type = session.sessionType;

    if (type == null || type.timesLaps) {
      return RlEmptyState(
        icon: Icons.hourglass_top_rounded,
        title: strings.sessionSummaryScoringTitle,
        message: strings.sessionSummaryScoringBody,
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
/// Theoretical best first, because *"you had a 1:52.3 in you"* is the most
/// motivating thing here and every serious tool leads with it. Then where the
/// time actually went. Only then the scores — which describe the session,
/// where the two above it say what to do about it.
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
        if (TheoreticalBestCard.canRender(summary)) ...<Widget>[
          TheoreticalBestCard(summary: summary),
          const SizedBox(height: AppSpacing.lg),
        ],

        OpportunitiesSection(
          sessionId: sessionId,
          onSeeAll: () => Navigator.of(
            context,
          ).push(SessionSegmentsScreen.route(sessionId)),
        ),

        const SizedBox(height: AppSpacing.lg),
        SessionScores(summary: summary),

        const SizedBox(height: AppSpacing.lg),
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
              value: summary.bestLap?.label ?? '—',
              label: strings.sessionSummaryBestLap,
              subLabel: switch ((summary.bestLap, summary.avgLap)) {
                (final LapTime best, final LapTime avg) => best.deltaLabel(avg),
                _ => null,
              },
            ),
            RlStatTile(
              icon: Icons.route_outlined,
              value: '${summary.lapCount ?? '—'}',
              label: strings.sessionSummaryLapCount,
            ),
            RlStatTile(
              icon: Icons.timer_outlined,
              value: summary.totalTime?.label ?? '—',
              label: strings.sessionSummaryTotalTime,
            ),
            RlStatTile(
              icon: Icons.speed_outlined,
              value: switch (summary.topSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              label: strings.sessionSummaryTopSpeed,
            ),
          ],
        ),
      ],
    );
  }
}

class _LapRow extends StatelessWidget {
  const _LapRow({
    required this.lap,
    required this.isBest,
    required this.isWorst,
    required this.best,
    required this.onTap,
  });

  final StoredLap lap;
  final bool isBest;
  final bool isWorst;
  final StoredLap? best;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    // Green, not the purple the mini-sector strip uses for a session best.
    // Purple there means "no lap has been quicker through this corner"; here
    // the row *is* the quickest lap, and a driver scanning the list reads
    // green as the one to beat without having to learn a second convention.
    final Color? tone = isBest
        ? palette.success
        : isWorst
        ? palette.danger
        : null;
    final String label = lap.isOutLap
        ? strings.sessionSummaryOutLap
        : strings.sessionSummaryLapNumber(lap.lapNumber);

    // The best lap is the reference everything else is measured against, so
    // showing its own delta ("+0.00") next to it would be noise, not
    // information.
    final String? delta =
        (!isBest && lap.duration != null && best?.duration != null)
        ? lap.duration!.deltaLabel(best!.duration!)
        : null;

    // A lap that isn't clean is dimmed and named. `unclassified` is dimmed
    // too — it has not been judged, and letting it read as clean would launder
    // every session recorded before the classifier existed.
    final bool isClean = lap.quality.isClean;

    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: context.typography.bodyLarge?.copyWith(
                    color: tone ?? (isClean ? palette.ink : palette.inkMuted),
                  ),
                ),
                if (!isClean) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    LapQualityCopy.label(lap.quality, strings),
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (delta != null) ...<Widget>[
            Text(
              delta,
              style: context.typography.labelMedium?.copyWith(
                color: tone ?? palette.inkFaint,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Text(
            lap.duration?.label ?? '—',
            style: AppTypography.numeric(
              size: 16,
              color: tone ?? (isClean ? palette.ink : palette.inkMuted),
            ),
          ),
        ],
      ),
    );

    // A non-clean lap's tap explains the verdict; a clean one plays back.
    // Both are the same gesture on purpose — the row always answers.
    final VoidCallback? action = isClean
        ? onTap
        : () => showLapQualitySheet(context, lap);

    if (action == null) return content;
    return RlPressable(
      onPressed: action,
      scale: 0.99,
      semanticLabel: label,
      child: content,
    );
  }
}

class _OptimalLapRow extends StatelessWidget {
  const _OptimalLapRow({required this.optimalLap});

  final LapTime optimalLap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              strings.sessionSummaryOptimalLap,
              style: context.typography.bodyLarge?.copyWith(
                color: palette.accent,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          Text(
            optimalLap.label,
            style: AppTypography.numeric(size: 16, color: palette.accent),
          ),
        ],
      ),
    );
  }
}
