import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../settings/application/units_controller.dart';
import '../../shell/shell_tab.dart';
import '../../tracks/presentation/widgets/track_layout_mark.dart';
import '../application/recording_upload_controller.dart';
import '../application/selected_track_controller.dart';
import '../application/session_recorder.dart';
import 'stopwatch_screen.dart';

/// Pick a track, arm the timer, drive.
class LapTimerScreen extends ConsumerStatefulWidget {
  const LapTimerScreen({super.key});

  @override
  ConsumerState<LapTimerScreen> createState() => _LapTimerScreenState();
}

class _LapTimerScreenState extends ConsumerState<LapTimerScreen> {
  // Crash recovery and the first upload attempt used to run from a post-frame
  // callback here. They live in `UploadScheduler` now: this screen is built
  // eagerly by the shell's IndexedStack, so a callback here fired once per
  // launch rather than once per visit, and racing it against the scheduler
  // would have meant one of the two silently losing to `uploadPending`'s
  // in-flight guard.

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SelectedTrack? track = ref.watch(selectedTrackProvider).valueOrNull;

    return RlScaffold(
      body: track == null
          ? RlEmptyState(
              icon: Icons.timer_outlined,
              title: strings.lapTimerEmptyTitle,
              message: strings.lapTimerEmptyBody,
              actionLabel: strings.tabTracks,
              onAction: () =>
                  ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
            )
          : _TrackReady(track: track),
    );
  }
}

class _TrackReady extends ConsumerWidget {
  const _TrackReady({required this.track});

  final SelectedTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<RecordedSession> pending =
        ref.watch(recordingsProvider).valueOrNull ?? const <RecordedSession>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.lg,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        _TrackHeader(track: track),
        const SizedBox(height: AppSpacing.xl),
        if (!track.canTimeLaps)
          _InlineExplainer(
            title: strings.lapTimerNoStartLineTitle,
            body: strings.lapTimerNoStartLineBody,
          )
        else
          _StartSection(track: track),
        if (pending.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          RlSectionHeader(label: strings.lapTimerPendingSection),
          for (final RecordedSession recording in pending)
            _PendingRow(recording: recording),
        ],
      ],
    );
  }
}

class _TrackHeader extends ConsumerWidget {
  const _TrackHeader({required this.track});

  final SelectedTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final Distance? length = track.config.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            TrackLayoutMark(config: track.config, size: 56),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.track.name,
                    style: context.typography.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    <String>[
                      track.config.name,
                      if (length != null) length.lengthLabel(units, strings),
                    ].join(' · '),
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        RlListRow(
          label: strings.lapTimerChangeTrack,
          icon: Icons.swap_horiz_rounded,
          onTap: () =>
              ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
        ),
      ],
    );
  }
}

class _InlineExplainer extends StatelessWidget {
  const _InlineExplainer({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: context.typography.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          body,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _StartSection extends ConsumerWidget {
  const _StartSection({required this.track});

  final SelectedTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LocationAvailability> availability = ref.watch(
      locationAvailabilityProvider,
    );
    final LocationAvailability? state = availability.valueOrNull;

    if (state == null) return const SizedBox.shrink();
    if (!state.allowsBackground) return _PermissionNotice(state: state);

    return RlButton(
      label: context.strings.lapTimerStart,
      onPressed: () {
        final LapTimerSetup? setup = track.setup;
        if (setup == null) return;
        Navigator.of(context).push(StopwatchScreen.route(setup));
      },
    );
  }
}

/// Explains why the timer can't start yet and offers the one action that can
/// fix it — a foreground-only grant needs the background escalation, a denial
/// needs re-asking, and a permanent denial or a disabled location service both
/// need a trip to system settings.
class _PermissionNotice extends ConsumerWidget {
  const _PermissionNotice({required this.state});

  final LocationAvailability state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.lapTimerPermissionTitle,
            style: context.typography.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            strings.lapTimerPermissionBody,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          RlButton(
            label: state.isRequestable
                ? strings.lapTimerPermissionAllow
                : strings.lapTimerPermissionSettings,
            variant: RlButtonVariant.secondary,
            onPressed: () => _act(ref),
          ),
        ],
      ),
    );
  }

  Future<void> _act(WidgetRef ref) async {
    final LocationService service = ref.read(locationServiceProvider);
    if (state == LocationAvailability.serviceDisabled) {
      await service.openLocationSettings();
    } else if (state.isRequestable) {
      final LocationAvailability after = await service.requestAlways();
      // A foreground-only grant that survives the escalation means no prompt
      // was shown and none ever will be: Android 11+ only takes the background
      // tier from the app's settings page, and iOS will not re-ask once Always
      // has been declined. Settings is the only route left, and the button has
      // to take it rather than sit there looking like it did nothing.
      if (after == LocationAvailability.grantedWhileInUse && after == state) {
        await service.openAppSettings();
      }
    } else {
      await service.openAppSettings();
    }
    ref.invalidate(locationAvailabilityProvider);
  }
}

class _PendingRow extends ConsumerWidget {
  const _PendingRow({required this.recording});

  final RecordedSession recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      DateFormatting.mediumDate(
                        recording.startedAt,
                        strings.localeName,
                      ),
                      style: context.typography.bodyLarge,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      strings.lapTimerPendingSubtitle(
                        recording.lapCount,
                        recording.sampleCount,
                      ),
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              if (recording.uploadState == RecordingUploadState.uploading)
                Text(
                  strings.lapTimerUploading,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
            ],
          ),
          if (recording.uploadState == RecordingUploadState.failed) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            RlNotice(
              message: strings.lapTimerUploadFailed(
                recording.failureMessage ?? strings.errorUnknown,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: RlButton(
                    label: strings.lapTimerRetry,
                    variant: RlButtonVariant.secondary,
                    size: RlButtonSize.compact,
                    onPressed: () => ref
                        .read(recordingUploadControllerProvider.notifier)
                        .retry(recording.id, strings: strings),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: RlButton(
                    label: strings.lapTimerDiscardConfirm,
                    variant: RlButtonVariant.danger,
                    size: RlButtonSize.compact,
                    onPressed: () => _confirmDiscard(context, ref),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.lapTimerDiscardTitle,
      message: strings.lapTimerDiscardBody,
      confirmLabel: strings.lapTimerDiscardConfirm,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true) return;
    await ref
        .read(recordingUploadControllerProvider.notifier)
        .discard(recording.id);
  }
}
