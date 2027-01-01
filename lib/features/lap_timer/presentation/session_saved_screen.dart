import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/recorded_session.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_progress_bar.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../sessions/application/session_sync_controller.dart';
import '../../sessions/application/sessions_providers.dart';
import '../../sessions/presentation/session_summary_screen.dart';
import '../../shell/application/upload_scheduler.dart';
import '../../tracks/application/track_config_names.dart';
import '../application/lap_timer_state.dart';
import '../application/recording_upload_controller.dart';
import '../application/session_recorder.dart';
import 'widgets/road_map.dart';
import 'widgets/session_type_display.dart';

/// What the driver sees when a session ends: that it is safe on the phone,
/// how it went, and where its upload has got to.
class SessionSavedScreen extends ConsumerStatefulWidget {
  const SessionSavedScreen({
    required this.recordingId,
    required this.setup,
    required this.bestLap,
    required this.lapCount,
    required this.end,
    this.noLaps = false,
    this.driven = const <GeoPoint>[],
    super.key,
  });

  static Route<void> route({
    required String recordingId,
    required LapTimerSetup setup,
    required LapTime? bestLap,
    required int lapCount,
    required SessionEnd end,
    bool noLaps = false,
    List<GeoPoint> driven = const <GeoPoint>[],
  }) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'session_saved'),
      fullscreenDialog: true,
      builder: (_) => SessionSavedScreen(
        recordingId: recordingId,
        setup: setup,
        bestLap: bestLap,
        lapCount: lapCount,
        end: end,
        noLaps: noLaps,
        driven: driven,
      ),
    );
  }

  final String recordingId;
  final LapTimerSetup setup;
  final LapTime? bestLap;

  /// Laps that crossed the line at both ends, as the timer counted them.
  final int lapCount;

  /// The recorder ended the session because the car left the track.
  final SessionEnd end;

  /// Started as laps, and the car never reached the start line.
  final bool noLaps;

  /// The way a session without laps went. Empty where there are laps.
  final List<GeoPoint> driven;

  @override
  ConsumerState<SessionSavedScreen> createState() => _SessionSavedScreenState();
}

class _SessionSavedScreenState extends ConsumerState<SessionSavedScreen> {
  /// The recording as last seen. Kept because the local copy is deleted once
  /// the server's own has synced down, which is exactly when the summary
  /// becomes available.
  RecordedSession? _recording;

  /// True from the first frame until this screen's own upload attempt is over,
  /// so a recording that is merely queued behind it doesn't read as offline.
  bool _attempting = true;

  /// How much of the screen's height the drive's map gets. Leaves the upload
  /// in view under it.
  static const double _mapShare = 0.42;

  @override
  void initState() {
    super.initState();
    // Listened to rather than read in `build`, because no frame is drawn while
    // the phone is locked. An upload that finishes then has its local copy
    // deleted before `build` runs again, and the summary would never open.
    ref.listenManual<AsyncValue<List<RecordedSession>>>(recordingsProvider, (
      _,
      AsyncValue<List<RecordedSession>> next,
    ) {
      for (final RecordedSession recording
          in next.valueOrNull ?? const <RecordedSession>[]) {
        if (recording.id == widget.recordingId) _recording = recording;
      }
    }, fireImmediately: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_upload()));
  }

  Future<void> _retry() async {
    if (_attempting) return;
    setState(() => _attempting = true);
    // The scheduler leaves a recording the server refused alone.
    if (_recording?.uploadState == RecordingUploadState.failed) {
      await ref
          .read(recordingUploadControllerProvider.notifier)
          .retry(widget.recordingId);
      if (!mounted) return;
    }
    await _upload();
  }

  Future<void> _upload() async {
    try {
      await ref.read(uploadSchedulerProvider.notifier).uploadNow();
    } finally {
      if (mounted) setState(() => _attempting = false);
    }
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    ref.watch(recordingsProvider);
    final RecordedSession? recording = _recording;
    final bool uploading =
        _attempting || ref.watch(recordingUploadControllerProvider);

    final UploadProgress? progress = ref.watch(uploadProgressProvider);
    final SessionSyncState sync = ref.watch(sessionSyncControllerProvider);
    final bool syncing = sync.isSyncing;

    // Enabled by the session arriving, not by the upload finishing: until the
    // sync after it lands, the summary would open on "not found".
    final String? sessionId = recording?.remoteSessionId;
    final bool canView =
        sessionId != null &&
        ref.watch(sessionByIdProvider(sessionId)).valueOrNull != null;

    return RlScaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.xl,
                  AppSpacing.page,
                  0,
                ),
                children: <Widget>[
                  _Heading(
                    setup: widget.setup,
                    end: widget.end,
                    noLaps: widget.noLaps,
                  ),
                  if (widget.bestLap case final LapTime best) ...<Widget>[
                    const SizedBox(height: AppSpacing.xl),
                    _BestLap(best: best),
                  ],
                  if (widget.driven.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * _mapShare,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(AppRadii.xl),
                        ),
                        child: RoadMap.finished(route: widget.driven),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else
                    const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
                  _Figures(
                    lapCount: widget.setup.timesLaps ? widget.lapCount : null,
                    total: recording?.duration,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _UploadStatus(
                    state: recording?.uploadState,
                    uploading: uploading,
                    percent: progress?.recordingId == widget.recordingId
                        ? progress?.percent
                        : null,
                    syncing: _attempting || syncing,
                    ready: canView,
                    failure:
                        recording?.uploadState == RecordingUploadState.uploaded
                        ? sync.failure
                        : ref.watch(uploadFailuresProvider)[widget.recordingId],
                    onRetry: () => unawaited(_retry()),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                children: <Widget>[
                  RlButton(
                    label: strings.sessionSavedViewSummary,
                    onPressed: canView
                        ? () => Navigator.of(context).pushReplacement(
                            SessionSummaryScreen.route(sessionId),
                          )
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  RlButton(
                    label: strings.actionDone,
                    variant: RlButtonVariant.quiet,
                    onPressed: _close,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends ConsumerWidget {
  const _Heading({
    required this.setup,
    required this.end,
    required this.noLaps,
  });

  final LapTimerSetup setup;
  final SessionEnd end;
  final bool noLaps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final TextStyle? muted = context.typography.bodyMedium?.copyWith(
      color: context.palette.inkMuted,
    );
    final TrackConfigNames? names = ref.watch(
      trackConfigNamesProvider,
    )[setup.trackConfigId];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          names == null
              ? setup.sessionType.label(strings)
              : '${names.trackName} · ${names.configName}',
          style: muted,
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          header: true,
          child: Text(
            strings.sessionSavedTitle,
            style: context.typography.headlineMedium,
          ),
        ),
        if (end != SessionEnd.driver) ...<Widget>[
          const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
          Text(
            end == SessionEnd.parked
                ? strings.sessionSavedParked
                : strings.sessionSavedAutoEnded,
            style: muted,
          ),
        ],
        if (noLaps) ...<Widget>[
          const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
          Text(strings.sessionSavedNoLaps, style: muted),
        ],
      ],
    );
  }
}

class _BestLap extends StatelessWidget {
  const _BestLap({required this.best});

  final LapTime best;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      children: <Widget>[
        RlGlyph(RlGlyphs.flag, size: 22, color: palette.accent),
        const SizedBox(width: AppSpacing.md - AppSpacing.xxs),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              best.label,
              style: AppTypography.numeric(
                size: 30,
                color: palette.ink,
              ).copyWith(letterSpacing: -0.8),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md - AppSpacing.xxs),
        Text(
          context.strings.sessionSavedBestLap,
          style: context.typography.bodyMedium?.copyWith(
            fontSize: 14,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.lapCount, required this.total});

  /// Null for a discipline that has no laps to count.
  final int? lapCount;
  final Duration? total;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _Card(
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            if (lapCount case final int laps) ...<Widget>[
              Expanded(
                child: _Figure(
                  value: '$laps',
                  label: strings.sessionSummaryLapCount,
                ),
              ),
              VerticalDivider(width: 1, color: context.palette.hairline),
            ],
            Expanded(
              child: _Figure(
                value: switch (total) {
                  final Duration t => LapTime.fromMilliseconds(
                    t.inMilliseconds,
                  ).clockLabel,
                  null => '—',
                },
                label: strings.sessionSummaryTotalTime,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: AppTypography.numeric(size: 18, color: palette.ink),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: context.typography.bodySmall?.copyWith(
              fontSize: 13,
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the upload has got to, and whether the driver has to wait for it.
class _UploadStatus extends StatelessWidget {
  const _UploadStatus({
    required this.state,
    required this.uploading,
    required this.percent,
    required this.syncing,
    required this.ready,
    required this.failure,
    required this.onRetry,
  });

  final RecordingUploadState? state;

  /// An attempt is running, whether or not it has reached this recording yet.
  final bool uploading;

  /// How much has been sent, or null while nothing is.
  final int? percent;

  /// This screen's attempt is still running, or the uploaded session is on its
  /// way back down.
  final bool syncing;

  /// The summary can be opened.
  final bool ready;

  /// Why the last attempt stopped, when it did.
  final AppFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? sent = percent;
    final bool sending = sent != null && sent < 100;
    final (
      RlGlyphs glyph,
      Color tint,
      Color ink,
      String label,
      String? body,
      bool busy,
    ) = switch (state) {
      RecordingUploadState.uploaded => (
        RlGlyphs.check,
        palette.linkUp,
        palette.linkUp,
        strings.sessionSavedUploaded,
        ready
            ? null
            : syncing
            ? strings.sessionSavedSyncingBody
            : failure?.describe(strings),
        !ready && syncing,
      ),
      // Discard lives on its card in Sessions.
      RecordingUploadState.failed => (
        RlGlyphs.cloudOff,
        palette.destructive,
        palette.destructive,
        strings.sessionsPendingSheetTitle,
        (failure ?? const UnknownFailure()).describe(strings),
        false,
      ),
      RecordingUploadState.pending when !uploading => (
        RlGlyphs.cloudOff,
        palette.linkPending,
        palette.linkPending,
        strings.sessionsPendingSheetTitle,
        failure?.describe(strings) ?? strings.sessionSavedWaitingBody,
        false,
      ),
      _ => (
        RlGlyphs.cloud,
        palette.inkMuted,
        palette.ink,
        sending
            ? strings.sessionSavedUploadingPercent(sent)
            : sent == null
            ? strings.sessionSavedUploading
            : strings.sessionSavedUploadFinishing,
        strings.sessionSavedUploadingBody,
        true,
      ),
    };

    return _Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md + AppSpacing.xxs,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.surfaceRaised,
                shape: BoxShape.circle,
              ),
              child: RlGlyph(glyph, size: 20, color: tint),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    liveRegion: true,
                    // Without the number, or a screen reader says every one.
                    label: sending ? strings.sessionSavedUploading : label,
                    excludeSemantics: true,
                    child: Text(
                      label,
                      style: context.typography.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  if (sending) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    RlProgressBar(value: sent / 100),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  if (body != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      body,
                      style: context.typography.bodySmall?.copyWith(
                        fontSize: 13,
                        color: palette.inkMuted,
                      ),
                    ),
                  ],
                  if (!busy && !ready && !syncing) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    RlButton(
                      label: strings.actionTryAgain,
                      variant: RlButtonVariant.secondary,
                      size: RlButtonSize.compact,
                      expand: false,
                      onPressed: onRetry,
                    ),
                  ],
                ],
              ),
            ),
            if (busy && !sending) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              const RlActivityDots(),
            ],
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: child,
    );
  }
}
