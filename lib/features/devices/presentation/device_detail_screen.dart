import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_gps_signal.dart';
import '../../../services/bluetooth/device_information.dart';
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
import 'widgets/bluetooth_gate.dart';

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
    final DeviceInformation? info =
        (ref.watch(deviceInformationProvider).valueOrNull ??
        const <String, DeviceInformation>{})[device.hardwareId];
    final UnitSystem units = ref.watch(unitsProvider);

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.devicesInfoTitle,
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
              info: info,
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
    this.info,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final DeviceConnectAttempt attempt;
  final UnitSystem units;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;
  final DeviceInformation? info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool busy = attempt.inProgress || link == DeviceLinkState.connecting;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: AppSpacing.gutter),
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
              info: info,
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
          if (attempt.failure != null && !busy) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            RlNotice(message: attempt.failure!.describe(strings)),
          ],

          const SizedBox(height: AppSpacing.lg),
          if (link.isConnected)
            RlButton(
              label: strings.devicesDisconnectAction,
              variant: RlButtonVariant.secondary,
              onPressed: () => ref
                  .read(deviceConnectionControllerProvider.notifier)
                  .disconnect(device.hardwareId),
            )
          else
            RlButton(
              label: strings.devicesConnectAction,
              isBusy: busy,
              onPressed: () => _connect(context, ref),
            ),
        ],
      ),
    );
  }

  /// The radio is checked here rather than on the way in, so a screen that is
  /// mostly a table of facts stays a table of facts.
  Future<void> _connect(BuildContext context, WidgetRef ref) async {
    if (!await ensureBluetoothReady(context, ref)) return;
    await ref
        .read(deviceConnectionControllerProvider.notifier)
        .connect(device.hardwareId, device.deviceType);
  }
}

/// The device's facts, one icon-led row apiece: connection status always, and
/// for a RaceBox, battery and GPS signal, then whatever it published about
/// itself.
///
/// The two halves behave differently on purpose. Battery and GPS are readings
/// off a live link, so their rows persist and their *values* fall back to a
/// placeholder when it drops. What the device says it is — model, serial,
/// revisions, maker — is not a reading at all, so those rows appear once the
/// device has answered and then simply stay.
class _InfoTable extends StatelessWidget {
  const _InfoTable({
    required this.device,
    required this.link,
    required this.units,
    this.battery,
    this.gpsSignal,
    this.info,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final UnitSystem units;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;
  final DeviceInformation? info;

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
    ];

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

      // Only what the device actually published. A row reading "--" beside
      // "Hardware" forever would state that we know the revision and it is
      // blank, when the truth is this unit does not carry that characteristic
      // — and every field in the service is optional.
      final DeviceInformation published = info ?? const DeviceInformation();
      for (final (IconData icon, String label, String? value)
          in <(IconData, String, String?)>[
            (
              Icons.devices_other_rounded,
              strings.devicesModelLabel,
              published.modelNumber,
            ),
            (
              Icons.tag_rounded,
              strings.devicesSerialNumberLabel,
              published.serialNumber,
            ),
            (
              Icons.system_update_alt_rounded,
              strings.devicesFirmwareLabel,
              published.firmwareRevision,
            ),
            (
              Icons.memory_rounded,
              strings.devicesHardwareLabel,
              published.hardwareRevision,
            ),
            (
              Icons.factory_rounded,
              strings.devicesManufacturerLabel,
              published.manufacturer,
            ),
          ]) {
        if (value == null) continue;
        rows.add(
          _InfoRow(
            icon: icon,
            // Muted throughout: these are facts, not status. Tinting them the
            // way the link and battery rows are tinted would invent a
            // good/bad reading where there is none.
            tone: palette.inkMuted,
            label: label,
            value: value,
          ),
        );
      }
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
            style: context.typography.bodyLarge?.copyWith(color: palette.ink),
          ),
        ],
      ),
    );
  }
}
