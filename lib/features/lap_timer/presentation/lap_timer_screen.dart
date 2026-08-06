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
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../devices/application/devices_controller.dart';
import '../../devices/presentation/device_detail_screen.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../devices/presentation/pairing_screen.dart';
import '../../devices/presentation/widgets/device_card.dart';
import '../../shell/shell_tab.dart';
import '../../tracks/application/track_editor_target.dart';
import '../../tracks/presentation/track_detail_screen.dart';
import '../../tracks/presentation/track_editor_screen.dart';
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
    final TimerTrack? timerTrack = ref.watch(timerTrackProvider).valueOrNull;

    return RlScaffold(
      body: timerTrack == null
          ? const _NoTrack()
          : _TrackReady(timerTrack: timerTrack),
    );
  }
}

/// Nothing picked, and nothing nearby to pick for them.
///
/// Two ways out, because there are genuinely two situations: a driver at a
/// circuit Orion knows, who needs the catalog, and a driver at one it does not,
/// who needs a pen.
class _NoTrack extends ConsumerWidget {
  const _NoTrack();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlEmptyState(
      icon: Icons.timer_outlined,
      title: strings.lapTimerEmptyTitle,
      message: strings.lapTimerEmptyBody,
      actionLabel: strings.tabTracks,
      onAction: () =>
          ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
      secondaryActionLabel: strings.trackEditorAction,
      onSecondaryAction: () => _draw(context),
    );
  }

  Future<void> _draw(BuildContext context) async {
    final NavigatorState navigator = Navigator.of(context);
    final String? created = await navigator.push<String?>(
      TrackEditorScreen.route(const NewTrack()),
    );
    if (created == null) return;
    await navigator.push(TrackDetailScreen.route(created));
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
                const TimerTrackHint(),
                if (nearby != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  TrackSwitchNudge(nearby: nearby),
                ] else if (ref.watch(notAtAnyKnownTrackProvider)) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  const TrackCreateNudge(),
                ],
                const SizedBox(height: AppSpacing.lg),
                RlSectionHeader(label: strings.timerReadySection),
                _ReadyRow(readiness: readiness),
                const _PhoneGpsNotice(),
                if (!track.canTimeLaps) ...<Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  _InlineExplainer(
                    title: strings.lapTimerNoStartLineTitle,
                    body: strings.lapTimerNoStartLineBody,
                  ),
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

/// Where a pre-flight slot leads.
///
/// A GPS slot blocked by the phone's own location permission or service goes
/// straight to [_resolveLocationBlock] — there is no device to send a driver
/// to for that, so the tap acts instead of navigating.
///
/// Otherwise: nothing paired means pairing. Something paired means its detail
/// screen, which needs a whole [ApiDevice] — and the local pairing mirror
/// holds only a hardware identifier, so the list has to be fetched to turn
/// one into the other. That screen is also where a device the radio can't
/// reach gets fixed: its Connect button already asks for the Bluetooth
/// permission or settings a blocked tile needed, so nothing here has to.
///
/// The fetch happens **here, on the tap**, not when the screen builds. The
/// timer is the tab a driver sits on with the engine running; spending a
/// request every time the shell rebuilds it, for a screen whose tiles are
/// mostly never tapped, is a cost paid by everyone for the few who tap.
///
/// At a circuit it fails, and the fallback is the devices list itself: it
/// fetches, it fails, and it says so, rather than this screen pretending to
/// know a device it never got.
Future<void> _openSlot(
  BuildContext context,
  WidgetRef ref,
  ReadySlot slot,
) async {
  final ReadyBlocker? blocker = slot.blocker;
  if (slot.kind == ReadySlotKind.gps && _isLocationBlocker(blocker)) {
    await _resolveLocationBlock(ref, blocker!);
    return;
  }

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

  ApiDevice? known = _findDevice(ref, hardwareId);
  if (known == null) {
    await ref.read(devicesControllerProvider.notifier).load();
    known = _findDevice(ref, hardwareId);
  }

  await navigator.push(
    known == null ? DevicesScreen.route() : DeviceDetailScreen.route(known),
  );
}

bool _isLocationBlocker(ReadyBlocker? blocker) => switch (blocker) {
  ReadyBlocker.locationPermission ||
  ReadyBlocker.locationSettings ||
  ReadyBlocker.locationService => true,
  _ => false,
};

/// Asks for location directly, the way [PairingScreen] asks for a device —
/// no RaceBox is involved when the phone's own receiver is what a driver is
/// falling back to, so nothing here should send them toward one.
Future<void> _resolveLocationBlock(WidgetRef ref, ReadyBlocker blocker) async {
  final LocationService service = ref.read(locationServiceProvider);
  switch (blocker) {
    case ReadyBlocker.locationPermission:
      final LocationAvailability before = await service.availability();
      final LocationAvailability after = await service.requestAlways();
      // A foreground-only grant that survives the escalation means no prompt
      // was shown and none ever will be: Android 11+ only takes the
      // background tier from the app's own settings page, and iOS will not
      // re-ask once Always has been declined once.
      if (after == LocationAvailability.grantedWhileInUse && after == before) {
        await service.openAppSettings();
      }
    case ReadyBlocker.locationSettings:
      await service.openAppSettings();
    case ReadyBlocker.locationService:
      await service.openLocationSettings();
    default:
      return;
  }
  ref.invalidate(locationAvailabilityProvider);
}

ApiDevice? _findDevice(WidgetRef ref, String hardwareId) {
  for (final ApiDevice device in ref.read(devicesControllerProvider).devices) {
    if (device.hardwareId == hardwareId) return device;
  }
  return null;
}

/// The two things a session records from, side by side.
class _ReadyRow extends ConsumerWidget {
  const _ReadyRow({required this.readiness});

  final SessionReadiness readiness;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched, not read on demand. `devicesControllerProvider` is autoDispose,
    // so a bare `ref.read` in the tap handler built it, loaded it, and let it
    // be torn down again before the very next line could look at the result —
    // which is why tapping a connected RaceBox landed on the devices list
    // instead of the device it named. A listener for the row's lifetime keeps
    // what the load fetched.
    //
    // The second is the reconnect sweep, kept alive for as long as the
    // checklist is on screen. Without it paired hardware is only ever reached
    // from the devices tab, and a pre-flight check that reports "not answering"
    // about a RaceBox nobody has tried to reach is a checklist that fails
    // itself.
    ref
      ..watch(devicesControllerProvider)
      ..watch(deviceConnectionControllerProvider);

    // Intrinsic height so a one-line tile matches a two-line one. Without it
    // the pair sit at different heights and the row reads as a mistake.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ReadyTile(
              slot: readiness.gps,
              onTap: () => _openSlot(context, ref, readiness.gps),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ReadyTile(
              slot: readiness.vehicle,
              onTap: () => _openSlot(context, ref, readiness.vehicle),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says out loud that a paired logger is being ignored, and offers it back.
///
/// The fallback is chosen from a blocked pre-flight card, which then disappears
/// — leaving a green GPS tile that says "Phone GPS" and no trace of the RaceBox
/// the driver owns. This is that trace, and the way back.
class _PhoneGpsNotice extends ConsumerWidget {
  const _PhoneGpsNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(phoneGpsOverrideProvider)) return const SizedBox.shrink();
    if (ref.watch(pairedRaceBoxProvider) == null) {
      return const SizedBox.shrink();
    }

    final AppStrings strings = context.strings;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: RlNotice(
        tone: RlNoticeTone.info,
        message: strings.timerUsingPhoneGps,
        actionLabel: strings.timerUseRaceBoxAgain(
          DeviceCard.typeLabel(strings, ApiDeviceType.raceBoxMini),
        ),
        onAction: () =>
            ref.read(phoneGpsOverrideProvider.notifier).set(value: false),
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

    // Only ever about hardware the driver owns and we cannot reach. A slot with
    // nothing paired is not a disappointment, and GPS never gets here at all —
    // the button is dead until it is live.
    if (readiness.warnings.isNotEmpty && ref.read(warnBeforeStartProvider)) {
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
        // To the device itself, not to a scan list. Everything this sheet warns
        // about is already paired — it is here precisely because we cannot
        // reach it — and offering to pair it again would be answering a
        // question nobody asked.
        case PreStartChoice.fix:
          await _openSlot(context, ref, readiness.warnings.first);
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
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // **The pre-flight gate.** Grey rather than gone: a screen with no visible
    // action reads as broken, and a dead button with the reason printed above
    // it reads as blocked.
    //
    // The gate is why the stopwatch no longer opens on "Waiting for GPS…". A
    // driver who has committed to a session can do nothing about a receiver
    // with no fix; a driver still looking at this screen can move the car,
    // wake the logger, or fall back to the handset.
    final bool canStart = timerTrack.track.canTimeLaps && readiness.canStart;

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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (!canStart && readiness.isSettling) ...<Widget>[
                  Text(
                    strings.timerStartWaitingFix,
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                RlButton(
                  label: strings.lapTimerStart,
                  onPressed: canStart ? () => _start(context, ref) : null,
                ),
              ],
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
