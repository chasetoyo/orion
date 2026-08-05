import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../devices/application/devices_controller.dart';
import '../../devices/presentation/device_detail_screen.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../devices/presentation/pairing_screen.dart';
import '../../shell/shell_tab.dart';
import '../application/nearest_track.dart';
import '../application/recording_upload_controller.dart';
import '../application/selected_track_controller.dart';
import '../application/session_readiness.dart';
import '../application/session_recorder.dart';
import '../application/start_warning_preference.dart';
import 'stopwatch_screen.dart';
import 'widgets/pre_start_sheet.dart';
import 'widgets/ready_tile.dart';
import 'widgets/timer_track_card.dart';

/// Pick a track, check the hardware, drive.
///
/// Stateless, and it has to stay that way. Crash recovery and the first upload
/// attempt used to run from a post-frame callback here; they live in
/// `UploadScheduler` now, because the shell's `IndexedStack` builds this screen
/// eagerly, so a callback here fired once per launch rather than once per
/// visit. Anything with a lifetime belongs in a provider, not in this element.
class LapTimerScreen extends ConsumerWidget {
  const LapTimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final TimerTrack? timerTrack = ref.watch(timerTrackProvider).valueOrNull;

    return RlScaffold(
      body: timerTrack == null
          ? RlEmptyState(
              icon: Icons.timer_outlined,
              title: strings.lapTimerEmptyTitle,
              message: strings.lapTimerEmptyBody,
              actionLabel: strings.tabTracks,
              onAction: () =>
                  ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
            )
          : _TrackReady(timerTrack: timerTrack),
    );
  }
}

/// The scrolling body, and the one action pinned below it.
class _TrackReady extends ConsumerWidget {
  const _TrackReady({required this.timerTrack});

  final TimerTrack timerTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SelectedTrack track = timerTrack.track;
    final NearbyTrack? nearby = ref.watch(trackSwitchSuggestionProvider);
    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);
    final List<RecordedSession> pending =
        ref.watch(recordingsProvider).valueOrNull ?? const <RecordedSession>[];
    final LocationAvailability? availability = ref
        .watch(locationAvailabilityProvider)
        .valueOrNull;

    return Column(
      children: <Widget>[
        Expanded(
          child: RlPageWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.lg,
                AppSpacing.gutter,
                AppSpacing.lg,
              ),
              children: <Widget>[
                TimerTrackCard(timerTrack: timerTrack),
                if (nearby != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  TrackSwitchNudge(nearby: nearby),
                ],
                const SizedBox(height: AppSpacing.lg),
                RlSectionHeader(label: strings.timerReadySection),
                _ReadyRow(readiness: readiness),
                if (!track.canTimeLaps) ...<Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  _InlineExplainer(
                    title: strings.lapTimerNoStartLineTitle,
                    body: strings.lapTimerNoStartLineBody,
                  ),
                ],
                if (availability != null &&
                    !availability.allowsBackground) ...<Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  _PermissionNotice(state: availability),
                ],
                if (pending.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxl),
                  RlSectionHeader(label: strings.lapTimerPendingSection),
                  for (final RecordedSession recording in pending)
                    _PendingRow(recording: recording),
                ],
              ],
            ),
          ),
        ),
        _StartFooter(timerTrack: timerTrack, readiness: readiness),
      ],
    );
  }
}

/// The two things a session records from, side by side.
class _ReadyRow extends ConsumerWidget {
  const _ReadyRow({required this.readiness});

  final SessionReadiness readiness;

  /// Where a tile leads.
  ///
  /// Nothing paired means pairing. Something paired means its detail screen,
  /// which needs a whole [ApiDevice] — and the local pairing mirror holds only
  /// a hardware identifier, so the list has to be fetched to turn one into the
  /// other.
  ///
  /// That fetch happens **here, on the tap**, not when the screen builds. The
  /// timer is the tab a driver sits on with the engine running; spending a
  /// request every time the shell rebuilds it, for a screen whose tiles are
  /// mostly never tapped, is a cost paid by everyone for the few who tap.
  ///
  /// At a circuit it fails, and the fallback is the devices list itself: it
  /// fetches, it fails, and it says so, rather than this screen pretending to
  /// know a device it never got.
  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    ReadySlot slot,
  ) async {
    final NavigatorState navigator = Navigator.of(context);
    final String? hardwareId = slot.hardwareId;

    if (hardwareId == null) {
      final ApiDevice? paired = await navigator.push(
        PairingScreen.route(slot.type),
      );
      if (paired == null) return;
      await ref.read(devicesControllerProvider.notifier).addPaired(paired);
      return;
    }

    ApiDevice? known = _find(ref, hardwareId);
    if (known == null) {
      await ref.read(devicesControllerProvider.notifier).load();
      known = _find(ref, hardwareId);
    }

    await navigator.push(
      known == null ? DevicesScreen.route() : DeviceDetailScreen.route(known),
    );
  }

  ApiDevice? _find(WidgetRef ref, String hardwareId) {
    for (final ApiDevice device
        in ref.read(devicesControllerProvider).devices) {
      if (device.hardwareId == hardwareId) return device;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched, not read on demand. `devicesControllerProvider` is autoDispose,
    // so a bare `ref.read` in the tap handler built it, loaded it, and let it
    // be torn down again before the very next line could look at the result —
    // which is why tapping a connected RaceBox landed on the devices list
    // instead of the device it named. A listener for the row's lifetime keeps
    // what the load fetched.
    ref.watch(devicesControllerProvider);

    // Intrinsic height so a one-line tile matches a two-line one. Without it
    // the pair sit at different heights and the row reads as a mistake.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ReadyTile(
              slot: readiness.gps,
              onTap: () => _open(context, ref, readiness.gps),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ReadyTile(
              slot: readiness.vehicle,
              onTap: () => _open(context, ref, readiness.vehicle),
            ),
          ),
        ],
      ),
    );
  }
}

/// The one thing this screen exists to do, always in the same place.
class _StartFooter extends ConsumerWidget {
  const _StartFooter({required this.timerTrack, required this.readiness});

  final TimerTrack timerTrack;
  final SessionReadiness readiness;

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final LapTimerSetup? setup = timerTrack.track.setup;
    if (setup == null) return;

    if (!readiness.isFullyReady && ref.read(warnBeforeStartProvider)) {
      final PreStartChoice? choice = await showPreStartSheet(
        context: context,
        readiness: readiness,
      );
      if (!context.mounted) return;

      switch (choice) {
        // Dismissal is not consent. Backing out of a warning is the clearest
        // way a driver can say "wait".
        case null:
          return;
        case PreStartChoice.pair:
          await Navigator.of(
            context,
          ).push(PairingScreen.route(readiness.notReady.first.type));
          return;
        case PreStartChoice.startAndSilence:
          await ref.read(warnBeforeStartProvider.notifier).set(value: false);
        case PreStartChoice.start:
          break;
      }
      if (!context.mounted) return;
    }

    // A suggestion becomes a choice the moment it is driven on. Until then it
    // is never written, so a phone that merely passes a circuit does not
    // rewrite what the driver picked last weekend.
    if (timerTrack.isSuggestion) {
      await ref
          .read(selectedTrackConfigIdProvider.notifier)
          .select(timerTrack.track.config.id);
      if (!context.mounted) return;
    }

    await Navigator.of(context).push(StopwatchScreen.route(setup));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final bool hasLocation =
        ref.watch(locationAvailabilityProvider).valueOrNull?.allowsBackground ??
        false;
    // Grey rather than gone. A screen with no visible action reads as broken;
    // a dead button with the reason printed above it reads as blocked.
    final bool canStart = timerTrack.track.canTimeLaps && hasLocation;

    return Container(
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: RlPageWidth(
            child: RlButton(
              label: context.strings.lapTimerStart,
              onPressed: canStart ? () => _start(context, ref) : null,
            ),
          ),
        ),
      ),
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
