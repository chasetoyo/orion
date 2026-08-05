import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_gps_signal.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../application/device_connection_controller.dart';
import '../application/devices_controller.dart';
import 'pairing_screen.dart';
import 'widgets/device_card.dart';
import 'widgets/device_link_pill.dart';

/// One device: what it is, whether we can reach it, and how to fix it if not.
///
/// Reached by tapping a card. Every device gets one now — before this, only an
/// OBD-II adapter was tappable, straight through to its channel list, so a
/// RaceBox that would not connect offered a driver nothing at all to do about
/// it.
class DeviceDetailScreen extends ConsumerWidget {
  const DeviceDetailScreen({required this.device, super.key});

  static Route<void> route(ApiDevice device) => MaterialPageRoute<void>(
    builder: (_) => DeviceDetailScreen(device: device),
  );

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final DeviceLinkState link =
        (ref.watch(deviceLinkStatesProvider).valueOrNull ??
            const <String, DeviceLinkState>{})[device.hardwareId] ??
        DeviceLinkState.disconnected;
    final DeviceConnectAttempt attempt =
        ref.watch(deviceConnectionControllerProvider)[device.hardwareId] ??
        const DeviceConnectAttempt();
    final DeviceBattery? battery =
        (ref.watch(deviceBatteryProvider).valueOrNull ??
        const <String, DeviceBattery>{})[device.hardwareId];
    final DeviceGpsSignal? gpsSignal =
        (ref.watch(deviceGpsSignalProvider).valueOrNull ??
        const <String, DeviceGpsSignal>{})[device.hardwareId];

    return RlScaffold(
      appBar: RlAppBar(
        title: device.deviceName,
        eyebrow: strings.devicesDetailTitle,
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: <Widget>[
          RlPageWidth(
            child: _Identity(
              device: device,
              link: link,
              attempt: attempt,
              battery: battery,
              gpsSignal: gpsSignal,
            ),
          ),
          if (device.deviceType == ApiDeviceType.veepeak)
            RlPageWidth(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: RlListRow(
                  label: strings.devicesChannelsAction,
                  icon: Icons.tune_rounded,
                  onTap: () =>
                      Navigator.of(context).push(ObdChannelsScreen.route()),
                ),
              ),
            ),
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.xl,
                AppSpacing.gutter,
                AppSpacing.xl,
              ),
              child: RlButton(
                label: strings.devicesRemoveConfirm,
                variant: RlButtonVariant.ghost,
                onPressed: () => _remove(context, ref),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Unpairs, then leaves — the card this screen describes is gone, and a
  /// detail screen for a device the account no longer holds is a dead end.
  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRemoveSheetTitle,
      message: strings.devicesRemoveSheetBody(device.deviceName),
      confirmLabel: strings.devicesRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final DeviceRemoval removal = await ref
        .read(devicesControllerProvider.notifier)
        .remove(device);
    if (!removal.didRemove) return;

    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);
    navigator.pop();
  }
}

class _Identity extends ConsumerWidget {
  const _Identity({
    required this.device,
    required this.link,
    required this.attempt,
    this.battery,
    this.gpsSignal,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final DeviceConnectAttempt attempt;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool busy = attempt.inProgress || link == DeviceLinkState.connecting;
    final BluetoothAvailability availability =
        ref.watch(bluetoothAvailabilityProvider).valueOrNull ??
        BluetoothAvailability.ready;
    // A device already linked has nothing to gain from this notice — nothing
    // is about to scan — so it is scoped to the moment a connect would
    // actually be attempted.
    final bool bluetoothBlocked = !availability.isReady && !link.isConnected;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  DeviceCard.typeLabel(strings, device.deviceType),
                  style: context.typography.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              DeviceLinkPill(state: link),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            switch (link) {
              DeviceLinkState.connected => strings.devicesConnectedLabel,
              DeviceLinkState.connecting => strings.devicesConnectingLabel,
              DeviceLinkState.disconnected => strings.devicesDisconnectedLabel,
            },
            style: context.typography.bodyMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
          if (device.deviceType == ApiDeviceType.raceBoxMini) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlCard(
              child: _InfoTable(
                device: device,
                battery: battery,
                gpsSignal: gpsSignal,
              ),
            ),
          ],
          if (battery != null && battery!.isLow) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              strings.devicesBatteryLowHint,
              style: context.typography.bodySmall?.copyWith(
                color: context.palette.warning,
              ),
            ),
          ],

          // Only ever the reason for an attempt that has finished. Leaving the
          // last failure on screen while a fresh one is running would have a
          // driver reading about the try before the one they are watching.
          if (attempt.failure != null &&
              !busy &&
              !bluetoothBlocked) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            RlNotice(message: attempt.failure!.describe(strings)),
          ],

          if (bluetoothBlocked) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            _BluetoothBlockedNotice(availability: availability),
          ] else if (link.isConnected) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlButton(
              label: strings.devicesDisconnectAction,
              variant: RlButtonVariant.secondary,
              onPressed: () => ref
                  .read(deviceConnectionControllerProvider.notifier)
                  .disconnect(device.hardwareId),
            ),
          ] else ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlButton(
              label: strings.devicesConnectAction,
              isBusy: busy,
              onPressed: () => ref
                  .read(deviceConnectionControllerProvider.notifier)
                  .connect(device.hardwareId, device.deviceType),
            ),
          ],

          // The repair path, offered only for the failure that can actually
          // mean the pairing is stale. Suggesting a re-pair for a device that
          // is simply switched off would teach drivers to unpair hardware that
          // was never broken.
          if (attempt.isMissing && !busy && !bluetoothBlocked) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            _StalePairing(device: device),
          ],
        ],
      ),
    );
  }
}

/// The RaceBox's facts, label beside value: battery and GPS signal once it
/// has answered, and its serial always — the serial is known the moment it's
/// paired, whether or not it's linked right now.
class _InfoTable extends StatelessWidget {
  const _InfoTable({required this.device, this.battery, this.gpsSignal});

  final ApiDevice device;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    final List<RlListRow> rows = <RlListRow>[];

    final DeviceBattery? currentBattery = battery;
    if (currentBattery != null) {
      rows.add(
        RlListRow(
          label: strings.devicesBatteryLabel,
          value: currentBattery.isCharging
              ? strings.devicesBatteryCharging(currentBattery.percent)
              : strings.devicesBatteryPercent(currentBattery.percent),
        ),
      );
    }

    final DeviceGpsSignal? signal = gpsSignal;
    if (signal != null) {
      rows.add(
        RlListRow(
          label: strings.devicesGpsSignalLabel,
          value: strings.devicesGpsSignalValue(
            _fixLabel(strings, signal.fix),
            signal.satellites,
          ),
        ),
      );
    }

    final (String label, String value) = _identityRow(strings, device);
    rows.add(RlListRow(label: label, value: value));

    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, color: context.palette.hairline),
          rows[i],
        ],
      ],
    );
  }

  static String _fixLabel(AppStrings strings, GpsFixQuality fix) =>
      switch (fix) {
        GpsFixQuality.none => strings.devicesGpsFixNone,
        GpsFixQuality.twoD => strings.devicesGpsFixTwoD,
        GpsFixQuality.threeD => strings.devicesGpsFixThreeD,
        GpsFixQuality.unknown => strings.devicesGpsFixUnknown,
      };

  /// A RaceBox's advertised name yields `RACEBOX-<serial>`
  /// (`SpringBluetoothService._deviceReportedId`) — a real serial a driver
  /// can match against the sticker on the unit. Anything else is a platform
  /// handle (a MAC, or an opaque iOS UUID) that happens to have resolved for
  /// this device and is labelled for what it is instead.
  static (String, String) _identityRow(AppStrings strings, ApiDevice device) {
    const String prefix = 'RACEBOX-';
    if (device.hardwareId.startsWith(prefix)) {
      return (
        strings.devicesSerialNumberLabel,
        device.hardwareId.substring(prefix.length),
      );
    }
    return (strings.devicesDeviceIdLabel, device.hardwareId);
  }
}

/// Bluetooth is off, or the permission was refused — shown in place of the
/// Connect button, since attempting one would only run out a scan window.
class _BluetoothBlockedNotice extends ConsumerWidget {
  const _BluetoothBlockedNotice({required this.availability});

  final BluetoothAvailability availability;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool isAdapterOff = availability == BluetoothAvailability.adapterOff;
    final String message = isAdapterOff
        ? strings.pairingAdapterOffBody
        : strings.pairingPermissionBody;

    final (
      String actionLabel,
      VoidCallback onAction,
    ) = availability.isRequestable
        ? (strings.pairingPermissionAllow, () => _request(ref))
        : !isAdapterOff
        ? (
            strings.pairingPermissionSettings,
            () => ref.read(bluetoothServiceProvider).openAppSettings(),
          )
        : (
            strings.actionRetry,
            () => ref.invalidate(bluetoothAvailabilityProvider),
          );

    return RlNotice(
      message: message,
      tone: RlNoticeTone.info,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  Future<void> _request(WidgetRef ref) async {
    await ref.read(bluetoothServiceProvider).request();
    ref.invalidate(bluetoothAvailabilityProvider);
  }
}

/// Unpair-and-rescan, for a device the radio can no longer recognise.
///
/// The case this exists for: a driver forgets the adapter in the phone's
/// Bluetooth settings. Neither a RaceBox nor a VEEPEAK encrypts its
/// characteristics, so no bond is needed to talk to either and no OS pairing
/// dialog stands in the way — but on iOS the identifier Orion recorded is a
/// Core Bluetooth UUID, which is a fact about that pairing rather than about
/// the device, and forgetting can retire it. The hardware is then sitting
/// there advertising and Orion cannot match it to the row on the account.
///
/// The only repair is a new identifier, which means a new pairing. Perseus
/// permits one device per type per account, so the old row has to go first or
/// the registration is refused as a duplicate.
class _StalePairing extends ConsumerWidget {
  const _StalePairing({required this.device});

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(strings.devicesRepairTitle, style: context.typography.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.devicesRepairBody,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.devicesRepairAction,
          variant: RlButtonVariant.secondary,
          onPressed: () => _repair(context, ref),
        ),
      ],
    );
  }

  Future<void> _repair(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRepairSheetTitle,
      message: strings.devicesRepairSheetBody(device.deviceName),
      confirmLabel: strings.devicesRepairConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final DevicesController devices = ref.read(
      devicesControllerProvider.notifier,
    );

    // Server first, exactly as an ordinary removal is. If Perseus refuses, the
    // device is still paired and the pairing screen would only walk into a
    // duplicate — the list's own notice reports it.
    final DeviceRemoval removal = await devices.remove(device);
    if (!removal.didRemove) {
      navigator.pop();
      return;
    }
    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);

    // Replaces this screen rather than stacking on it: the device it describes
    // no longer exists, so there is nothing to come back to.
    final ApiDevice? paired = await navigator.pushReplacement(
      PairingScreen.route(device.deviceType),
    );
    if (paired != null) await devices.addPaired(paired);
  }
}
