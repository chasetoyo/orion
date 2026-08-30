import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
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
import 'session_analysis_screen.dart';
import 'widgets/rating_radar.dart';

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
    // Fired for its side effect only — see the provider's own doc comment.
    // A failure here surfaces through this same AsyncValue's error branch.
    final AsyncValue<void> fetch = ref.watch(
      sessionSummaryFetchProvider(sessionId),
    );
    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(sessionId),
    );
    final StoredSession? value = session.valueOrNull;
    final AsyncValue<StoredSession?> combined = fetch.hasError
        ? AsyncError<StoredSession?>(fetch.error!, fetch.stackTrace!)
        : session;

    return RlScaffold(
      appBar: RlAppBar(
        title: value?.trackName ?? strings.sessionsUnknownTrack,
        eyebrow: value?.configName,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const Icon(Icons.insights_outlined, size: 20),
            semanticLabel: strings.analysisAction,
            onPressed: () => Navigator.of(
              context,
            ).push(SessionAnalysisScreen.route(sessionId)),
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
            child: session.hasSummary
                ? _ScoredSummary(summary: session.summary!, units: units)
                : _Unscored(session: session),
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

class _ScoredSummary extends StatelessWidget {
  const _ScoredSummary({required this.summary, required this.units});

  final StoredSessionSummary summary;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlSectionHeader(label: strings.sessionSummaryRatingSection),
        Center(
          child: RatingRadar(
            performance: summary.scorePerformance ?? 0,
            consistency: summary.scoreConsistency ?? 0,
            handling: summary.scoreHandling ?? 0,
            performanceLabel: strings.sessionSummaryScorePerformance,
            consistencyLabel: strings.sessionSummaryScoreConsistency,
            handlingLabel: strings.sessionSummaryScoreHandling,
          ),
        ),
        if (summary.scoreOverall case final double overall)
          Center(
            child: Column(
              children: <Widget>[
                Text(
                  overall.toStringAsFixed(1),
                  style: AppTypography.numeric(size: 32, color: palette.ink),
                ),
                Text(
                  strings.sessionSummaryScoreOverall,
                  style: context.typography.labelMedium?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ],
            ),
          ),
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

    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: context.typography.bodyLarge?.copyWith(
                color: tone ?? palette.ink,
              ),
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
            style: AppTypography.numeric(size: 16, color: tone ?? palette.ink),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return RlPressable(
      onPressed: onTap,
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
