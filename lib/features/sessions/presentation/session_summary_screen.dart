import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../lap_timer/presentation/widgets/road_map.dart';
import '../../sharing/application/shared_session.dart';
import '../../sharing/presentation/session_access_screen.dart';
import '../../sharing/presentation/shared_session_screen.dart';
import '../../tracks/application/track_config_names.dart';
import '../../tracks/presentation/widgets/track_layout_mark.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/lap_trace_providers.dart';
import '../application/saved_session_data.dart';
import '../application/session_export_controller.dart';
import '../application/session_listing.dart';
import '../application/session_removal_controller.dart';
import '../application/sessions_providers.dart';
import 'drive_replay_screen.dart';
import 'lap_playback_screen.dart';
import 'share_session_sheet.dart';
import 'summary/best_lap_row.dart';
import 'summary/drive_summary.dart';
import 'summary/driver_score_card.dart';
import 'summary/laps_card.dart';
import 'summary/session_menu_sheet.dart';
import 'summary/stat_tiles.dart';
import 'summary/summary_header.dart';
import 'summary/summary_loading.dart';
import 'summary/time_lost_card.dart';
import 'summary/turns_card.dart';
import 'widgets/session_delete_sheet.dart';
import 'widgets/session_title.dart';

/// A session's scored summary: where it was, how quick, and the way in to the
/// score, the laps and the coaching.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'session_summary'),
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
    ref.watch(sessionDownloadProvider(sessionId));

    // A saved analysis is worth more than an error, even when the server has a
    // newer one. A session that is gone is the exception.
    final bool saved =
        (value?.summary?.isDetailed ?? false) ||
        (value?.summary?.isOutdated ?? false);
    final AsyncValue<StoredSession?> combined =
        fetchFailure != null && (!saved || fetchFailure is NotFoundFailure)
        ? AsyncError<StoredSession?>(fetchFailure, StackTrace.current)
        : session;

    // The list's card projection is cached for every session, so the best lap
    // and the overall score are usually here already. The page opens on those,
    // with the places of the rest kept, and fills in.
    final bool awaitingDetail = fetch.isLoading && !saved;

    return RlScaffold(
      body: switch (combined) {
        AsyncData<StoredSession?>(value: null) when awaitingDetail =>
          const _Frame(child: SizedBox.shrink()),
        AsyncLoading<StoredSession?>() when value == null => const _Frame(
          child: SizedBox.shrink(),
        ),
        AsyncError<StoredSession?>(:final Object error) => _Frame(
          child: RlFailureState(
            error: error,
            onRetry: () =>
                ref.refresh(sessionSummaryFetchProvider(sessionId).future),
          ),
        ),
        _ when value == null => _Frame(
          child: RlEmptyState(
            glyph: RlGlyphs.stopwatch,
            title: strings.errorNotFound,
            message: strings.sessionsEmptyBody,
          ),
        ),
        _ => _SummaryBody(
          sessionId: sessionId,
          session: value,
          awaitingDetail: awaitingDetail,
        ),
      },
    );
  }
}

/// A back button over a plain body, for the states that have no hero.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Align(alignment: Alignment.centerLeft, child: _BackButton()),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return RlIconButton(
      icon: const RlGlyph(RlGlyphs.chevronLeft),
      semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }
}

class _SummaryBody extends ConsumerStatefulWidget {
  const _SummaryBody({
    required this.sessionId,
    required this.session,
    required this.awaitingDetail,
  });

  final String sessionId;
  final StoredSession session;

  /// The summary is only the list's few figures so far, or not here at all.
  final bool awaitingDetail;

  @override
  ConsumerState<_SummaryBody> createState() => _SummaryBodyState();
}

class _SummaryBodyState extends ConsumerState<_SummaryBody> {
  /// How far the page takes to dissolve under the header.
  static const double _fade = AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final String sessionId = widget.sessionId;
    final StoredSession session = widget.session;
    final SessionExportState export = ref.watch(
      sessionExportControllerProvider(sessionId),
    );
    final AppFailure? removal = ref.watch(sessionRemovalControllerProvider);
    final StoredSessionSummary? summary = session.summary;
    // A session that never times laps stays blank: nothing will ever score it,
    // so "scoring in progress" would be a wait that never ends.
    final bool awaiting = widget.awaitingDetail;
    final bool unscored = summary == null && session.timesLaps && !awaiting;
    if (summary != null && !awaiting && !session.isFreeDrive) {
      // The list builds a card as it scrolls into view. Asked for only then,
      // its graph would still be loading when it got there.
      ref
        ..listen(sessionTimeLostProvider(sessionId), (_, _) {})
        ..listen(sessionTurnsProvider(sessionId), (_, _) {});
    }
    final EdgeInsets safe = MediaQuery.paddingOf(context);

    return Column(
      children: <Widget>[
        SizedBox(height: safe.top),
        if (SharedSessionId.matches(sessionId))
          SummaryHeader(
            session: session,
            byline: SharedSessionByline(sessionId: sessionId),
            // All there is to do with one of these is take it off the list.
            onMenu:
                ref
                        .watch(sharedSessionProvider(sessionId))
                        .valueOrNull
                        ?.sharedWithYou ??
                    false
                ? () => showSharedSessionMenu(context, sessionId)
                : null,
          )
        else
          SummaryHeader(session: session, onMenu: () => _showMenu(context)),
        Expanded(
          // A mask rather than a painted gradient, because the backdrop is
          // one itself and no single colour would match it.
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const <Color>[Color(0x00FFFFFF), Color(0xFFFFFFFF)],
              stops: <double>[0, _fade / bounds.height],
            ).createShader(bounds),
            child: CustomScrollView(
              slivers: <Widget>[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    _fade,
                    AppSpacing.page,
                    unscored ? 0 : safe.bottom + AppSpacing.xl,
                  ),
                  sliver: SliverList.list(
                    children: <Widget>[
                      if (export.failure != null) ...<Widget>[
                        RlNotice(
                          message: export.failure!.describe(context.strings),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (removal != null) ...<Widget>[
                        RlNotice(message: removal.describe(context.strings)),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _Hero(session: session, awaitingDetail: awaiting),
                      if (session.isFreeDrive &&
                          SharedSessionId.matches(sessionId)) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          context.strings.sharedDriveHiddenEnds,
                          style: context.typography.bodySmall?.copyWith(
                            color: context.palette.inkMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      if (summary != null && session.isFreeDrive && awaiting)
                        const SizedBox.shrink()
                      else if (summary != null && session.isFreeDrive)
                        DriveSummary(session: session, summary: summary)
                      else if (summary != null)
                        ..._scored(session, summary),
                    ],
                  ),
                ),
                // Fills what the outline leaves, so the message sits in the
                // middle of it.
                if (unscored)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: safe.bottom),
                      child: _Unscored(session: session),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _scored(StoredSession session, StoredSessionSummary summary) {
    final LapTime? best = summary.bestLap;
    final bool awaiting = widget.awaitingDetail;
    return <Widget>[
      if (best != null)
        BestLapRow(session: session, best: best, awaitingSummary: awaiting),
      SummaryTiles(
        session: session,
        summary: summary,
        awaitingSummary: awaiting,
      ),
      const SizedBox(height: AppSpacing.xl + AppSpacing.xxs),
      SettledSize(
        child: DriverScoreCard(
          sessionId: session.id,
          summary: summary,
          awaitingSummary: awaiting,
        ),
      ),
      // Each brings its own gap, so one with nothing to show leaves no hole.
      SettledSize(
        child: LapsCard(
          sessionId: session.id,
          hasLaps: best != null,
          awaitingSummary: awaiting,
        ),
      ),
      // Whether the rest belong on the page is only known from the analysis,
      // and they start below what a phone shows first.
      if (!awaiting) ...<Widget>[
        if (best != null)
          SettledSize(
            child: TimeLostCard(sessionId: session.id, best: best),
          ),
        SettledSize(
          child: TurnsCard(
            sessionId: session.id,
            cleanLaps: summary.cleanLapCount,
          ),
        ),
      ],
    ];
  }

  Future<void> _showMenu(BuildContext context) async {
    final StoredSession session = widget.session;
    final SessionMenuChoice? choice = await showSessionMenu(
      context: context,
      session: session,
      config: ref.read(trackConfigsByIdProvider)[session.trackConfigId],
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case SessionMenuChoice.access:
        await Navigator.of(
          context,
        ).push(SessionAccessScreen.route(widget.sessionId));
      case SessionMenuChoice.share:
        await ShareSessionSheet.show(context, session: session);
      case SessionMenuChoice.export:
        await ref
            .read(sessionExportControllerProvider(widget.sessionId).notifier)
            .export(trackName: session.trackName, startedAt: session.startedAt);
      case SessionMenuChoice.delete:
        await _confirmDelete(context);
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final StoredSession session = widget.session;
    final bool confirmed = await confirmSessionDelete(
      context,
      title: sessionTitle(session, context.strings),
      startedAt: session.startedAt,
    );
    if (!confirmed || !context.mounted) return;
    final bool gone = await ref
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));
    if (gone && context.mounted) Navigator.of(context).maybePop();
  }
}

/// The layout's outline, or a free drive's route. A tap replays the best lap,
/// or the drive.
class _Hero extends ConsumerWidget {
  const _Hero({required this.session, required this.awaitingDetail});

  final StoredSession session;

  /// Only the list's figures are here, so the laps aren't asked for yet.
  final bool awaitingDetail;

  static const double _height = 208;
  static const double _driveHeight = 340;

  /// On a phone too short for the best lap and the score to share the first
  /// screen with a full-size outline.
  static const double _shortScreen = 700;
  static const double _shortHeight = 144;
  static const double _shortDriveHeight = 240;

  static const double _line = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final bool short = MediaQuery.sizeOf(context).height < _shortScreen;
    if (session.isFreeDrive) {
      return SizedBox(
        height: short ? _shortDriveHeight : _driveHeight,
        child: _DriveRoute(sessionId: session.id),
      );
    }
    final double height = short ? _shortHeight : _height;
    final Widget outline = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => TrackLayoutMark(
        config: ref.watch(trackConfigsByIdProvider)[session.trackConfigId],
        size: box.maxWidth,
        height: height,
        strokeWidth: _line,
        padding: AppSpacing.sm,
        color: palette.accent,
        dot: palette.ink,
        dotRing: palette.canvas,
      ),
    );
    final int? lap = awaitingDetail
        ? null
        : _lapToReplay(
            ref.watch(sessionLapsProvider(session.id)).valueOrNull ??
                const <StoredLap>[],
          );
    if (lap == null) return outline;
    return _ReplayTap(
      label: context.strings.summaryReplayLap(lap),
      route: () =>
          LapPlaybackScreen.route(sessionId: session.id, lapNumber: lap),
      child: outline,
    );
  }

  /// The best lap, else the first finished one: a session with no clean lap
  /// can still be watched.
  static int? _lapToReplay(List<StoredLap> laps) =>
      (LapAnalysis.bestAndWorstLap(laps).best ??
              laps.where((StoredLap l) => l.isRaced).firstOrNull)
          ?.lapNumber;
}

/// Opens a replay from the drawing of what it replays.
class _ReplayTap extends StatelessWidget {
  const _ReplayTap({
    required this.label,
    required this.route,
    required this.child,
  });

  final String label;
  final Route<void> Function() route;
  final Widget child;

  @override
  Widget build(BuildContext context) => RlPressable(
    onPressed: () => Navigator.of(context).push(route()),
    semanticLabel: label,
    // A bare drawing, which the shade would put a box around.
    darkenOnPress: false,
    child: child,
  );
}

/// The drive's route on the roads, or nothing while it loads or if it cannot:
/// the figures below stand on their own. The same trace the list row drew, so
/// coming from the list it needs no request of its own.
class _DriveRoute extends ConsumerWidget {
  const _DriveRoute({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiSessionTrace? trace = ref
        .watch(driveRouteProvider(sessionId))
        .valueOrNull;
    return FadeInLate(
      child: trace == null || trace.points.length < 2
          ? null
          : _ReplayTap(
              label: context.strings.freeDriveReplay,
              route: () => DriveReplayScreen.route(sessionId),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _RouteMap(trace: trace),
                  // In the strip the route is kept out of, by the credits.
                  const Positioned(
                    left: AppSpacing.sm,
                    bottom: AppSpacing.sm,
                    child: _PlayMark(),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Says the map can be pressed, and what for. The press is the whole map's.
class _PlayMark extends StatelessWidget {
  const _PlayMark();

  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: palette.accent, shape: BoxShape.circle),
      child: RlGlyph(RlGlyphs.play, size: 14, color: palette.onAccent),
    );
  }
}

class _RouteMap extends StatelessWidget {
  const _RouteMap({required this.trace});

  final ApiSessionTrace trace;

  @override
  Widget build(BuildContext context) {
    final List<ApiTracePoint> points = trace.points;
    final double gapS = dropoutGapS(<double>[
      for (final ApiTracePoint p in points) p.elapsedS,
    ]);
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      child: RoadMap.finished(
        route: <GeoPoint>[for (final ApiTracePoint p in points) p.position],
        breaks: <int>{
          for (int i = 1; i < points.length; i++)
            if (points[i].elapsedS - points[i - 1].elapsedS > gapS) i,
        },
      ),
    );
  }
}

/// Why a circuit session has no score yet, and a way to ask again once the
/// server has stopped trying.
class _Unscored extends ConsumerStatefulWidget {
  const _Unscored({required this.session});

  final StoredSession session;

  @override
  ConsumerState<_Unscored> createState() => _UnscoredState();
}

class _UnscoredState extends ConsumerState<_Unscored> {
  bool _asking = false;
  AppFailure? _failure;

  Future<void> _retry() async {
    setState(() {
      _asking = true;
      _failure = null;
    });
    final AppFailure? failure = await ref
        .read(sessionSummaryFetchProvider(widget.session.id).notifier)
        .retryScoring();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    if (!widget.session.analysisStalled) {
      return RlEmptyState(
        glyph: RlGlyphs.stopwatch,
        title: strings.sessionSummaryScoringTitle,
        message: strings.sessionSummaryScoringBody,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlEmptyState(
          glyph: RlGlyphs.stopwatch,
          title: strings.sessionSummaryScoringStalledTitle,
          message: strings.sessionSummaryScoringStalledBody,
          actionLabel: strings.actionTryAgain,
          isActionBusy: _asking,
          onAction: _retry,
        ),
        if (_failure case final AppFailure failure)
          RlNotice(message: failure.describe(strings)),
      ],
    );
  }
}
