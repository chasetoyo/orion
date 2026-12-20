import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../lap_timer/presentation/widgets/session_type_display.dart';
import '../../settings/application/units_controller.dart';
import '../../tracks/application/track_config_names.dart';
import '../../tracks/presentation/widgets/track_layout_mark.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/session_export_controller.dart';
import '../application/session_insights_providers.dart';
import '../application/session_listing.dart';
import '../application/session_removal_controller.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'lap_times_screen.dart';
import 'widgets/coaching_teaser.dart';
import 'widgets/drive_route_mark.dart';
import 'widgets/free_drive_card.dart';
import 'widgets/lap_gap_chart.dart';
import 'widgets/score_summary_card.dart';
import 'widgets/session_title.dart';
import 'widgets/summary_section_header.dart';

/// A session's scored summary: where it was, how quick, and the way in to the
/// score, the laps and the coaching.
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
    // usually attached already, and it is not the one this screen renders.
    // Drawing a scorecard from it would flash blank sub-scores before the real
    // thing lands.
    final bool awaitingDetail =
        fetch.isLoading && !(value?.summary?.isDetailed ?? false);

    return RlScaffold(
      body: switch (combined) {
        AsyncLoading<StoredSession?>() => const SizedBox.shrink(),
        _ when awaitingDetail => const SizedBox.shrink(),
        // A session deleted on another device 404s here, and reads as
        // "couldn't find it" rather than as something having gone wrong.
        AsyncError<StoredSession?>(:final Object error) => _Frame(
          child: RlEmptyState(
            glyph: RlGlyphs.warning,
            title: strings.errorTitle,
            message: error is AppFailure
                ? error.describe(strings)
                : strings.errorUnknown,
          ),
        ),
        _ when value == null => _Frame(
          child: RlEmptyState(
            glyph: RlGlyphs.stopwatch,
            title: strings.errorNotFound,
            message: strings.sessionsEmptyBody,
          ),
        ),
        _ => _SummaryBody(sessionId: sessionId, session: value),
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

class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({required this.sessionId, required this.session});

  final String sessionId;
  final StoredSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final SessionExportState export = ref.watch(
      sessionExportControllerProvider(sessionId),
    );
    final StoredSessionSummary? summary = session.summary;
    final bool scored = summary != null && !summary.isFreeDrive;

    // Back and the menu sit on the map and scroll away with it. Pinned, they
    // floated over every card below with nothing behind them.
    return ListView(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top,
        bottom: AppSpacing.xxl,
      ),
      children: <Widget>[
        _Hero(session: session, onMore: () => _showMenu(context, ref)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _Heading(session: session),
              if (export.failure != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                RlNotice(message: strings.sessionExportFailed),
              ],
              const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
              if (scored) ...<Widget>[
                _BestLapCard(sessionId: sessionId, summary: summary),
                const SizedBox(height: AppSpacing.md),
              ],
              switch (summary) {
                null => _Unscored(session: session),
                // Decided by the server's own `no_laps` reason rather than
                // the session type: the reason is what the scorer actually
                // concluded, and a session recorded before the type column
                // existed still has one.
                final StoredSessionSummary s when s.isFreeDrive =>
                  FreeDriveCard(
                    sessionId: sessionId,
                    summary: s,
                    units: units,
                    wallClock: _wallClockOf(session),
                  ),
                final StoredSessionSummary s => _KeyFigures(
                  sessionId: sessionId,
                  summary: s,
                  units: units,
                ),
              },
              if (scored) ...<Widget>[
                const SizedBox(height: AppSpacing.xxl),
                Semantics(
                  header: true,
                  child: Text(
                    context.strings.summaryDriverScore,
                    style: context.typography.titleLarge?.copyWith(
                      fontSize: 22,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ScoreSummaryCard(sessionId: sessionId, summary: summary),
                // Each section brings its own gap, so one that has
                // nothing to show leaves no hole behind it.
                _LapTimesSection(sessionId: sessionId),
                CoachingTeaser(sessionId: sessionId),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showMenu(BuildContext context, WidgetRef ref) async {
    final _MenuChoice? choice = await showRlSheet<_MenuChoice>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: sheetContext.strings.summaryMoreOptions,
        children: <Widget>[
          // Plain rows rather than a card: a filled card on the sheet's own
          // surface read as shading around each button. Undense, so the
          // targets are as big as the page's own rows.
          RlRowDensity(
            dense: false,
            child: Column(
              children: <Widget>[
                RlListRow(
                  label: sheetContext.strings.summaryExport,
                  glyph: RlGlyphs.external,
                  showChevron: false,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_MenuChoice.export),
                ),
                Divider(height: 1, color: sheetContext.palette.hairline),
                RlListRow(
                  label: sheetContext.strings.summaryDelete,
                  glyph: RlGlyphs.trash,
                  tone: sheetContext.palette.destructive,
                  showChevron: false,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_MenuChoice.delete),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case _MenuChoice.export:
        await ref
            .read(sessionExportControllerProvider(sessionId).notifier)
            .export(trackName: session.trackName, startedAt: session.startedAt);
      case _MenuChoice.delete:
        await _confirmDelete(context, ref);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.sessionsRemoveSheetTitle,
      message: strings.sessionsRemoveSheetBody(sessionTitle(session, strings)),
      confirmLabel: strings.sessionsRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    final bool gone = await ref
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));
    if (gone && context.mounted) Navigator.of(context).maybePop();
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
}

enum _MenuChoice { export, delete }

/// The layout's outline, large, with the start point marked. The track list
/// draws its layouts the same way, so the page reads as one family.
class _Hero extends ConsumerWidget {
  const _Hero({required this.session, required this.onMore});

  final StoredSession session;
  final VoidCallback onMore;

  static const double _height = 230;
  static const double _mapWidth = 360;
  static const double _mapHeight = 180;
  static const double _line = 2.5;

  // A route is an open line with room around it, not a layout filling the box.
  static const double _driveHeight = 240;
  static const double _driveMapHeight = 170;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final bool freeDrive = session.summary?.isFreeDrive ?? false;
    return SizedBox(
      height: freeDrive ? _driveHeight : _height,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: _height - _mapHeight,
            height: freeDrive ? _driveMapHeight : _mapHeight,
            // A free drive has no layout to draw, so it draws where it went.
            child: freeDrive
                ? _DriveRoute(sessionId: session.id)
                : Center(
                    child: TrackLayoutMark(
                      config: ref.watch(
                        trackConfigsByIdProvider,
                      )[session.trackConfigId],
                      size: _mapWidth,
                      height: _mapHeight,
                      strokeWidth: _line,
                      padding: AppSpacing.md,
                      color: palette.accent,
                      halo: palette.surfaceRaised,
                      dot: palette.ink,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const _BackButton(),
                RlIconButton(
                  icon: const RlGlyph(RlGlyphs.more),
                  semanticLabel: context.strings.summaryMoreOptions,
                  onPressed: onMore,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The drive's route from the speed trace, or nothing while it loads or if it
/// cannot: the figures below stand on their own.
class _DriveRoute extends ConsumerWidget {
  const _DriveRoute({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiSessionTrace? trace = ref
        .watch(
          sessionTraceProvider((
            sessionId: sessionId,
            channel: TraceChannel.speed,
            lapNumber: null,
          )),
        )
        .valueOrNull;
    if (trace == null || trace.points.length < 2) {
      return const SizedBox.shrink();
    }
    final List<double> elapsed = <double>[
      for (final ApiTracePoint p in trace.points) p.elapsedS,
    ];
    return DriveRouteMark(
      positions: <GeoPoint>[
        for (final ApiTracePoint p in trace.points) p.position,
      ],
      elapsedS: elapsed,
      maxGapS: dropoutGapS(elapsed),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.session});

  final StoredSession session;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DateTime? started = session.startedAt;
    // A free drive has no layout; when it ran is what tells one from another.
    final String? layout = (session.summary?.isFreeDrive ?? false)
        ? _timeRange(session, strings)
        : session.configName;
    final String? date = started == null
        ? null
        : DateFormatting.dayOfWeekDate(started.toLocal(), strings.localeName);
    final String context_ = <String>[?date, ?layout].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          header: true,
          // Wraps rather than shrinking: the track name is what the page is
          // about.
          child: Text(
            sessionTitle(session, strings),
            style: context.typography.headlineMedium,
          ),
        ),
        if (context_.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            context_,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}

String? _timeRange(StoredSession session, AppStrings strings) {
  final DateTime? start = session.startedAt;
  final DateTime? end = session.endedAt;
  if (start == null || end == null) return null;
  return strings.freeDriveTimeRange(
    DateFormatting.clockTime(start.toLocal(), strings.localeName),
    DateFormatting.clockTime(end.toLocal(), strings.localeName),
  );
}

/// The session's six figures, as a filled card of two columns,
/// hairline-divided, matching the cards above and below it.
class _KeyFigures extends ConsumerWidget {
  const _KeyFigures({
    required this.sessionId,
    required this.summary,
    required this.units,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final UnitSystem units;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? mph = summary.topSpeedMph;
    final double? avgMph = _avgSpeedMph(summary);
    final ({double lat, double long})? peaks = _peaks(
      ref.watch(sessionGgProvider(sessionId)).valueOrNull,
    );
    final double? g = summary.topAccelG;
    final List<_Stat> stats = <_Stat>[
      _Stat(
        RlGlyphs.stopwatch,
        summary.totalTime?.label ?? '—',
        strings.sessionSummaryTotalTime,
      ),
      _Stat(
        RlGlyphs.laps,
        '${summary.lapCount ?? '—'}',
        strings.sessionSummaryLapCount,
      ),
      _Stat(
        RlGlyphs.gauge,
        mph == null ? '—' : Speed.fromMph(mph).label(units, strings),
        strings.sessionSummaryTopSpeed,
      ),
      _Stat(
        RlGlyphs.average,
        avgMph == null ? '—' : Speed.fromMph(avgMph).label(units, strings),
        strings.summaryAvgSpeed,
      ),
      _Stat(
        RlGlyphs.target,
        summary.avgLap?.label ?? '—',
        strings.summaryAvgLap,
      ),
      // Lateral and longitudinal apart when the phone's axes were turned into
      // the car's. Unaligned, they are the phone's axes, so only the combined
      // figure is honest.
      if (peaks != null)
        _Stat(
          RlGlyphs.crosshair,
          strings.summaryGForceAxes(
            peaks.lat.toStringAsFixed(1),
            peaks.long.toStringAsFixed(1),
          ),
          strings.summaryMaxGAxes,
        )
      else
        _Stat(
          RlGlyphs.crosshair,
          g == null ? '—' : strings.summaryGForce(g.toStringAsFixed(1)),
          strings.summaryMaxG,
        ),
    ];

    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      child: ColoredBox(
        color: palette.surface,
        child: Column(
          children: <Widget>[
            for (int row = 0; row < 3; row++) ...<Widget>[
              if (row > 0) Divider(height: 1, color: palette.hairline),
              IntrinsicHeight(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _StatCell(stat: stats[row * 2])),
                    VerticalDivider(width: 1, color: palette.hairline),
                    Expanded(child: _StatCell(stat: stats[row * 2 + 1])),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static ({double lat, double long})? _peaks(ApiSessionGg? gg) {
    if (gg == null || !gg.aligned || gg.points.isEmpty) return null;
    double lat = 0;
    double long = 0;
    for (final ApiGgPoint p in gg.points) {
      lat = math.max(lat, p.latG.abs());
      long = math.max(long, p.longG.abs());
    }
    return (lat: lat, long: long);
  }
}

/// Distance over time, because the server sends no average of its own.
double? _avgSpeedMph(StoredSessionSummary s) {
  final double? metres = s.totalDistanceM;
  final int? ms = s.totalTimeMs;
  if (metres == null || ms == null || ms <= 0) return null;
  const double metresPerSecondToMph = 2.2369362920544;
  return metres / (ms / 1000) * metresPerSecondToMph;
}

class _Stat {
  const _Stat(this.glyph, this.value, this.label);

  final RlGlyphs glyph;
  final String value;
  final String label;
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md + AppSpacing.xxs,
        horizontal: AppSpacing.lg,
      ),
      child: Row(
        children: <Widget>[
          RlGlyph(stat.glyph, size: 18, color: palette.accent),
          const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Shrinks rather than cutting off: a figure with its end
                // missing is a different figure.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    stat.value,
                    maxLines: 1,
                    style: AppTypography.numeric(
                      size: 17,
                      color: palette.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  stat.label,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The best lap, and how far it sits from the two laps worth chasing: the
/// driver's own best at this layout, and the optimal lap stitched from the
/// session's quickest segments.
class _BestLapCard extends ConsumerWidget {
  const _BestLapCard({required this.sessionId, required this.summary});

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LapTime? best = summary.bestLap;
    if (best == null) return const SizedBox.shrink();

    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredLap? bestLap = LapAnalysis.bestAndWorstLap(
      ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
          const <StoredLap>[],
    ).best;
    // A scaled reference came from another car, so it is not a lap this
    // driver has set here and does not belong under "all-time best".
    final LapTime? allTime =
        summary.paceReferenceSource == PaceReferenceSource.personalBestVehicle
        ? summary.paceReference
        : null;
    final LapTime? optimal = ref.watch(sessionOptimalLapProvider(sessionId));

    // Full width even with no benchmark rows: their Expanded used to be the
    // only thing stretching the card, so without them it shrank to its text.
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg + AppSpacing.xxs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                bestLap == null
                    ? strings.summaryBestLapTitle
                    : strings.summaryBestLapOnLap(bestLap.lapNumber),
                style: context.typography.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                best.label,
                style: AppTypography.numeric(
                  size: 34,
                  color: palette.ink,
                  weight: FontWeight.w800,
                ).copyWith(height: 1, letterSpacing: -1),
              ),
              const SizedBox(height: AppSpacing.lg - _GapRow.inset),
              if (allTime != null)
                _GapRow(
                  label: strings.summaryAllTimeBest,
                  time: allTime,
                  gapMs: best.differenceTo(allTime),
                  last: false,
                ),
              // Always shown: a dash says the server had no optimal lap, where a
              // missing row read as a layout glitch.
              _GapRow(
                label: strings.sessionSummaryOptimalLap,
                time: optimal,
                gapMs: optimal?.differenceTo(best),
                last: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One benchmark and the signed gap to it: red when the lap is slower than the
/// benchmark, green when the benchmark is the quicker one still on offer.
class _GapRow extends StatelessWidget {
  const _GapRow({
    required this.label,
    required this.time,
    required this.gapMs,
    required this.last,
  });

  /// Space above and below a row's text, inside its hairline.
  static const double inset = AppSpacing.md - AppSpacing.xxs;

  final String label;

  /// Null shows a dash in place of the time and the gap.
  final LapTime? time;

  /// The last row sits on the card's own padding rather than adding more.
  final bool last;

  /// Positive means the best lap is slower than the benchmark; negative means
  /// the benchmark is faster than the best lap, so time is still available.
  final int? gapMs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? gapMs = this.gapMs;
    final bool slower = gapMs != null && gapMs > 0;
    final String sign = slower ? '+' : '\u2212';
    final String gap = gapMs == null
        ? ''
        : '$sign${(gapMs.abs() / 1000).toStringAsFixed(3)}';
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: inset, bottom: last ? 0 : inset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: palette.inkMuted,
                ),
              ),
            ),
            Text(
              time?.label ?? '\u2014',
              style: AppTypography.numeric(
                size: 17,
                color: palette.ink,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              gap,
              style: AppTypography.numeric(
                size: 14,
                color: slower ? palette.danger : palette.success,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gap-to-best bars, with the full lap table one tap away.
class _LapTimesSection extends ConsumerWidget {
  const _LapTimesSection({required this.sessionId});

  final String sessionId;

  /// Enough to read a session at a glance; the table behind "All laps" is the
  /// whole of it.
  static const int _chartRows = 15;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<StoredLap> laps =
        ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
        const <StoredLap>[];
    if (laps.isEmpty) return const SizedBox.shrink();

    final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(laps);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xxl),
        SummarySectionHeader(
          title: context.strings.summaryLapTimes,
          actionLabel: context.strings.summarySeeAll,
          onAction: () =>
              Navigator.of(context).push(LapTimesScreen.route(sessionId)),
        ),
        const SizedBox(height: AppSpacing.xs),
        LapGapChart(
          laps: laps,
          best: bestWorst.best,
          maxRows: _chartRows,
          onLapTap: (int lapNumber) => Navigator.of(context).push(
            LapPlaybackScreen.route(sessionId: sessionId, lapNumber: lapNumber),
          ),
        ),
      ],
    );
  }
}

/// Why there is no score, told apart.
///
/// **"Scoring in progress" is only true of a circuit session.** Perseus
/// computes summaries asynchronously, so a circuit session with none yet is
/// genuinely still being worked on and "check back shortly" is honest. Nothing
/// will ever score a free drive — there are no laps to score — and telling
/// that driver to wait is an empty state that never resolves, for a session
/// that is not broken.
class _Unscored extends StatelessWidget {
  const _Unscored({required this.session});

  final StoredSession session;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionType? type = session.sessionType;

    if (type == null || type.timesLaps) {
      // Stalled is told apart because "check back shortly" is wrong once the
      // server has stopped retrying: nothing is working on it any more.
      final bool stalled = session.analysisStalled;
      return RlEmptyState(
        glyph: RlGlyphs.stopwatch,
        title: stalled
            ? strings.sessionSummaryScoringStalledTitle
            : strings.sessionSummaryScoringTitle,
        message: stalled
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
