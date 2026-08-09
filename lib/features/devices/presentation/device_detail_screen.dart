import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_gps_signal.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../../settings/application/units_controller.dart';
import '../application/device_connection_controller.dart';
import '../application/devices_controller.dart';
import 'device_info_screen.dart';
import 'widgets/bluetooth_gate.dart';
import 'widgets/device_action_row.dart';
import 'widgets/device_card.dart';
import 'widgets/device_icon_placeholder.dart';
import 'widgets/device_readings_strip.dart';

/// One device: what it is, whether we can reach it, and how to fix it if not.
///
/// Reached by tapping a card. Every device gets one now — before this, only an
/// OBD-II adapter was tappable, straight through to its channel list, so a
/// RaceBox that would not connect offered a driver nothing at all to do about
/// it.
///
/// The screen opens on the hardware itself, then on everything it is reporting
/// right now, read across in one strip. That is the whole question someone
/// standing beside their car has. Everything that is a *fact* rather than a
/// reading — serials, revisions, what the device calls itself — sits behind the
/// Device info row, where it can be read out without being in the way.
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
    final bool isLowOnCharge =
        link.isConnected &&
        battery != null &&
        battery.isLow &&
        !battery.isCharging;

    return RlScaffold(
      appBar: RlAppBar(
        title: DeviceCard.typeLabel(strings, device.deviceType),
        eyebrow: DeviceCard.roleLabel(strings, device.deviceType),
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        children: <Widget>[
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  const Center(child: DeviceIconPlaceholder(size: 152)),
                  const SizedBox(height: AppSpacing.xl),
                  DeviceReadingsStrip(
                    device: device,
                    link: link,
                    units: units,
                    battery: battery,
                    gpsSignal: gpsSignal,
                  ),
                  if (isLowOnCharge) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      strings.devicesBatteryLowHint,
                      textAlign: TextAlign.center,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.warning,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  _LinkFailure(attempt: attempt, link: link),
                  DeviceActionGroup(
                    children: <Widget>[
                      DeviceActionRow(
                        icon: Icons.info_outline_rounded,
                        label: strings.devicesInfoAction,
                        showChevron: true,
                        onTap: () => Navigator.of(
                          context,
                        ).push(DeviceInfoScreen.route(device)),
                      ),
                      if (device.deviceType == ApiDeviceType.veepeak)
                        DeviceActionRow(
                          icon: Icons.tune_rounded,
                          label: strings.devicesChannelsAction,
                          showChevron: true,
                          onTap: () => Navigator.of(
                            context,
                          ).push(ObdChannelsScreen.route()),
                        ),
                      _LinkRow(device: device, link: link, attempt: attempt),
                      DeviceActionRow(
                        icon: Icons.delete_outline_rounded,
                        label: strings.devicesRemoveAction,
                        isDestructive: true,
                        onTap: () => _remove(context, ref),
                      ),
                    ],
                  ),
                ],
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

/// Why the last attempt failed, above the row that will try again.
///
/// Only ever the reason for an attempt that has *finished*. Leaving the last
/// failure on screen while a fresh one is running would have a driver reading
/// about the try before the one they are watching.
class _LinkFailure extends StatelessWidget {
  const _LinkFailure({required this.attempt, required this.link});

  final DeviceConnectAttempt attempt;
  final DeviceLinkState link;

  @override
  Widget build(BuildContext context) {
    final AppFailure? failure = attempt.failure;
    final bool busy = attempt.inProgress || link == DeviceLinkState.connecting;
    if (failure == null || busy) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: RlNotice(message: failure.describe(context.strings)),
    );
  }
}

/// Open the link, or close it — one row that reads back which of the two it
/// is about to do.
///
/// It sits in the action list rather than above it as a button. The link is
/// already reported by the strip at the top of the screen, so a full-width
/// gradient button underneath was a second, louder statement of the same
/// state; as a row it is simply the thing you tap when the strip says the
/// link is down.
class _LinkRow extends ConsumerWidget {
  const _LinkRow({
    required this.device,
    required this.link,
    required this.attempt,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final DeviceConnectAttempt attempt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool busy = attempt.inProgress || link == DeviceLinkState.connecting;

    if (link.isConnected) {
      return DeviceActionRow(
        icon: Icons.link_off_rounded,
        label: strings.devicesDisconnectAction,
        onTap: () => ref
            .read(deviceConnectionControllerProvider.notifier)
            .disconnect(device.hardwareId),
      );
    }

    return DeviceActionRow(
      icon: Icons.bluetooth_rounded,
      label: strings.devicesConnectAction,
      isBusy: busy,
      onTap: () => _connect(context, ref),
    );
  }

  /// The radio is checked here rather than on the way in, so a screen that is
  /// mostly a picture of some hardware stays a picture of some hardware.
  Future<void> _connect(BuildContext context, WidgetRef ref) async {
    if (!await ensureBluetoothReady(context, ref)) return;
    await ref
        .read(deviceConnectionControllerProvider.notifier)
        .connect(device.hardwareId, device.deviceType);
  }
}
