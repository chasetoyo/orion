import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../widgets/rl_activity_dots.dart';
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
import '../../settings/application/units_controller.dart';
import '../../shell/shell_tab.dart';
import '../application/location_access.dart';
import '../application/nearest_track.dart';
import '../application/recording_upload_controller.dart';
import '../application/selected_track_controller.dart';
import '../application/session_readiness.dart';
import '../application/session_recorder.dart';
import '../application/start_warning_preference.dart';
import 'stopwatch_screen.dart';
import 'widgets/phone_gps_sheet.dart';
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
    final AsyncValue<TimerTrack?> timerTrack = ref.watch(timerTrackProvider);

    return RlScaffold(
      body: switch (timerTrack) {
        AsyncData<TimerTrack?>(value: final TimerTrack track?) => _TrackReady(
          timerTrack: track,
        ),
        AsyncData<TimerTrack?>() => const _NoTrack(),
        _ => const _Settling(),
      },
    );
  }
}

/// The wait for a first fix, or for the catalogue.
///
/// Deliberately not the empty state: the answer is on its way, and telling a
/// driver they have no track only to replace it a second later is worse than
/// saying nothing.
class _Settling extends StatelessWidget {
  const _Settling();

  @override
  Widget build(BuildContext context) {
    return const Center(child: RlActivityDots());
  }
}

/// Nothing picked, and nothing anywhere to pick for them.
///
/// Only reachable with an empty catalogue or a phone that will not say where it
/// is — anything else gets the closest track stood up instead. Two ways out,
/// because there are genuinely two situations: a driver at a circuit Orion
/// knows, who needs the catalog, and a driver at one it does not, who needs a
/// pen.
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
      onSecondaryAction: () => createTrackForTimer(context, ref),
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

    return Column(
      children: <Widget>[
        Expanded(
          child: RlPageWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.gutter,
                AppSpacing.gutter,
                AppSpacing.lg,
              ),
              children: <Widget>[
                RlSectionHeader(
                  label: strings.timerTrackSection,
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                ),
                TimerTrackCard(timerTrack: timerTrack),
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
/// straight to [clearLocationBlock] — there is no device to send a driver to
/// for that, so the tap acts instead of navigating.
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
  if (slot.kind == ReadySlotKind.gps && isLocationBlocker(blocker)) {
    await clearLocationBlock(ref.read(locationServiceProvider), blocker!);
    ref.invalidate(locationAvailabilityProvider);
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

  /// The track is somewhere else entirely — say how far, and let them decide.
  ///
  /// The timer stands the closest catalogue track up by default, and "closest"
  /// is not "close": from home that is whichever circuit happens to be least
  /// far away. Timing against it produces a session on a start line the car
  /// never crossed. Still a sheet rather than a dead button, because the driver
  /// is the one who knows whether they are about to set off, and a distance we
  /// cannot measure is never an objection.
  Future<bool> _confirmDistance(BuildContext context, WidgetRef ref) async {
    final Distance? away = ref.read(timerTrackDistanceProvider);
    if (away == null || away.metres <= kTrackProximityRadius.metres) {
      return true;
    }

    final AppStrings strings = context.strings;
    final bool? go = await RlSheet.confirm(
      context: context,
      title: strings.timerFarTitle,
      message: strings.timerFarBody(
        timerTrack.track.track.name,
        away.awayLabel(ref.read(unitsProvider), strings),
      ),
      confirmLabel: strings.timerFarStart,
      cancelLabel: strings.actionCancel,
      icon: Icons.place_outlined,
    );
    return go == true;
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final LapTimerSetup? setup = timerTrack.track.setup;
    if (setup == null) return;

    // Asked before anything else. Every other gate below is about hardware,
    // and there is no point settling a receiver for a session at a circuit
    // three hundred miles away.
    if (!await _confirmDistance(context, ref)) return;
    if (!context.mounted) return;

    // The button is live and GPS is not covered, which leaves exactly one
    // reading: a paired logger that is not answering, and a driver who tapped
    // Start anyway. The sheet takes the decision and then holds them until the
    // handset actually has a fix, so nothing below this line has to care which
    // receiver got them here.
    if (!readiness.canStart) {
      final bool onPhone = await showPhoneGpsSheet(context: context);
      if (!onPhone || !context.mounted) return;
    }

    // Re-read rather than trusting the value this footer was built with: the
    // sheet above changed the GPS source and waited out a fix, which is long
    // enough for the adapter to have come or gone as well.
    final SessionReadiness current = ref.read(sessionReadinessProvider);

    // Only ever about hardware the driver owns and we cannot reach. A slot with
    // nothing paired is not a disappointment, and GPS never gets here at all —
    // it is settled by the gate above.
    if (current.warnings.isNotEmpty && ref.read(warnBeforeStartProvider)) {
      final PreStartChoice? choice = await showPreStartSheet(
        context: context,
        readiness: current,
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
          await _openSlot(context, ref, current.warnings.first);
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
    //
    // **Falling back is one of the ways through the gate, not a way around
    // it.** A paired logger that will not answer used to grey the button out
    // and leave the driver there — the phone in their hand has a receiver, and
    // the only thing missing was somewhere to say so. Tapping Start with a
    // quiet logger opens that conversation; it still does not open a stopwatch
    // without a fix.
    final bool canTime = timerTrack.track.canTimeLaps;
    final bool canStart = canTime && readiness.canStart;
    final bool canAsk = canTime && readiness.canFallBackToPhone;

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
                // Only while the button is genuinely dead. Printed above a live
                // one it would read as an instruction to wait, when the whole
                // point is that the driver no longer has to.
                if (!canStart && !canAsk && readiness.isSettling) ...<Widget>[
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
                  onPressed: canStart || canAsk
                      ? () => _start(context, ref)
                      : null,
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
