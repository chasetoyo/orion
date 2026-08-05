import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurements.dart';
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
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../../settings/application/units_controller.dart';
import '../application/device_connection_controller.dart';
import '../application/devices_controller.dart';
import 'pairing_screen.dart';
import 'widgets/device_card.dart';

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
    final UnitSystem units = ref.watch(unitsProvider);

    return RlScaffold(
      appBar: RlAppBar(
        title: DeviceCard.typeLabel(strings, device.deviceType),
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: context.palette.danger,
            ),
            bordered: false,
            semanticLabel: strings.devicesRemoveConfirm,
            onPressed: () => _remove(context, ref),
          ),
        ],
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
              units: units,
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
    required this.units,
    this.battery,
    this.gpsSignal,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final DeviceConnectAttempt attempt;
  final UnitSystem units;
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
                  strings.devicesInfoTitle,
                  style: context.typography.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          RlCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: _InfoTable(
              device: device,
              link: link,
              battery: battery,
              gpsSignal: gpsSignal,
              units: units,
            ),
          ),
          if (link.isConnected &&
              battery != null &&
              battery!.isLow) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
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

/// The device's facts, one icon-led row apiece: connection status always,
/// and for a RaceBox, battery, GPS signal and its serial once it has
/// answered. The serial is known the moment it's paired, whether or not it's
/// linked right now.
class _InfoTable extends StatelessWidget {
  const _InfoTable({
    required this.device,
    required this.link,
    required this.units,
    this.battery,
    this.gpsSignal,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final UnitSystem units;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool isRaceBox = device.deviceType == ApiDeviceType.raceBoxMini;

    final List<Widget> rows = <Widget>[
      _InfoRow(
        icon: Icons.label_outline_rounded,
        tone: palette.inkMuted,
        label: strings.devicesNameLabel,
        value: device.deviceName,
      ),
    ];

    if (isRaceBox) {
      final (String idLabel, String idValue) = _identityRow(strings, device);
      rows.add(
        _InfoRow(
          icon: Icons.fingerprint_rounded,
          tone: palette.inkMuted,
          label: idLabel,
          value: idValue,
        ),
      );
    }

    rows.add(
      _InfoRow(
        icon: switch (link) {
          DeviceLinkState.connected => Icons.bluetooth_connected_rounded,
          DeviceLinkState.connecting => Icons.bluetooth_searching_rounded,
          DeviceLinkState.disconnected => Icons.bluetooth_disabled_rounded,
        },
        tone: switch (link) {
          DeviceLinkState.connected => palette.linkUp,
          DeviceLinkState.connecting => palette.linkPending,
          DeviceLinkState.disconnected => palette.linkDown,
        },
        label: strings.devicesStatusLabel,
        value: switch (link) {
          DeviceLinkState.connected => strings.devicesStatusConnected,
          DeviceLinkState.connecting => strings.devicesStatusConnecting,
          DeviceLinkState.disconnected => strings.devicesStatusDisconnected,
        },
      ),
    );

    if (isRaceBox) {
      // Both are readings off a live link, not facts about the device — a
      // disconnected RaceBox has nothing to say about its charge or GPS
      // signal right now. The row stays so the table doesn't reshuffle
      // itself on every connect/disconnect; the placeholder is what changes.
      final DeviceBattery? currentBattery = link.isConnected ? battery : null;
      rows.add(
        _InfoRow(
          icon: currentBattery == null
              ? Icons.battery_unknown_rounded
              : currentBattery.isCharging
              ? Icons.battery_charging_full_rounded
              : Icons.battery_full_rounded,
          tone: currentBattery == null
              ? palette.inkFaint
              : currentBattery.isCharging
              ? palette.accent
              : currentBattery.isLow
              ? palette.warning
              : palette.success,
          label: strings.devicesBatteryLabel,
          value: currentBattery == null
              ? strings.devicesValuePlaceholder
              : currentBattery.isCharging
              ? strings.devicesBatteryCharging(currentBattery.percent)
              : strings.devicesBatteryPercent(currentBattery.percent),
        ),
      );

      final DeviceGpsSignal? signal = link.isConnected ? gpsSignal : null;
      rows.add(
        _InfoRow(
          icon: signal == null
              ? Icons.gps_off_rounded
              : signal.accuracyM != null
              ? Icons.gps_fixed_rounded
              : Icons.gps_not_fixed_rounded,
          tone: signal == null
              ? palette.inkFaint
              : signal.accuracyM != null
              ? palette.success
              : palette.inkFaint,
          label: strings.devicesGpsSignalLabel,
          value: signal == null
              ? strings.devicesValuePlaceholder
              : _gpsValue(strings, units, signal),
        ),
      );
    }

    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, color: palette.hairline),
          rows[i],
        ],
      ],
    );
  }

  static String _gpsValue(
    AppStrings strings,
    UnitSystem units,
    DeviceGpsSignal signal,
  ) {
    final int? accuracyM = signal.accuracyM;
    return <String>[
      if (accuracyM != null)
        units == UnitSystem.metric
            ? strings.timerReadyAccuracyMetres(accuracyM)
            : strings.timerReadyAccuracyFeet(
                Distance.fromMetres(accuracyM.toDouble()).feet.round(),
              ),
      strings.timerReadySatellites(signal.satellites),
    ].join(' · ');
  }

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

/// One fact about the device: a tinted icon, what it is, and its current
/// value in full contrast — the number a driver is here to read.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            value,
            style: context.typography.bodyLarge?.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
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
