import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/bluetooth/bluetooth_providers.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/device_connection_controller.dart';
import '../../application/devices_controller.dart';
import '../device_info_screen.dart';
import '../device_label.dart';
import 'bluetooth_gate.dart';
import 'device_action_row.dart';

/// Everything a driver can do about one paired device: read it, reach it,
/// or let it go.
///
/// Shared by the GPS and OBD-II screens, which each own the hardware they are
/// about. Two copies of "unpair this, but only after the server agrees" is
/// exactly the kind of thing that drifts.
class DeviceActions extends ConsumerWidget {
  const DeviceActions({required this.device, super.key});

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
    final AppFailure? removalFailure = ref.watch(
      devicesControllerProvider.select(
        (DevicesState state) => state.removalFailure,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _LinkFailure(attempt: attempt, link: link),
        if (removalFailure != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: RlNotice(message: removalFailure.describe(strings)),
          ),
        DeviceActionGroup(
          children: <Widget>[
            DeviceActionRow(
              icon: Icons.info_outline_rounded,
              label: strings.devicesInfoAction,
              showChevron: true,
              onTap: () =>
                  Navigator.of(context).push(DeviceInfoScreen.route(device)),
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
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRemoveSheetTitle,
      message: strings.devicesRemoveSheetBody(
        deviceLabel(strings, device.deviceType, device.deviceName),
      ),
      confirmLabel: strings.devicesRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    // Dismissal returns null, not false.
    if (confirmed != true) return;

    final DeviceRemoval removal = await ref
        .read(devicesControllerProvider.notifier)
        .remove(device);
    // A refusal is reported by the notice above, driven by state — nothing to
    // do here.
    if (!removal.didRemove) return;

    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);
  }
}

/// The same actions, for a screen that knows its device only by hardware id.
///
/// The GPS and OBD-II screens read the local pairing mirror. Unpairing is a
/// server call keyed by the row's own id, so the [ApiDevice] has to come from
/// the list, which those screens fetch as they open.
class PairedDeviceActions extends ConsumerWidget {
  const PairedDeviceActions({required this.hardwareId, super.key});

  final String hardwareId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DevicesState devices = ref.watch(devicesControllerProvider);
    final ApiDevice? device = devices.devices
        .where((ApiDevice d) => d.hardwareId == hardwareId)
        .firstOrNull;

    // Paired according to the phone, unknown to us according to the server —
    // which at a circuit means the fetch failed, not that the device is gone.
    // Say why rather than quietly offering nothing.
    if (device == null) {
      if (devices.failure case final AppFailure failure) {
        return RlNotice(
          message: failure.describe(context.strings),
          actionLabel: context.strings.actionTryAgain,
          isBusy: devices.isLoading,
          onAction: () => unawaited(
            ref.read(devicesControllerProvider.notifier).refreshManually(),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    return DeviceActions(device: device);
  }
}

/// What on the phone stopped the last attempt, above the row that will try
/// again.
///
/// A device that did not answer gets no message: the card above already says
/// it is not connected.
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
    if (busy || failure is! BluetoothFailure || !failure.isPhoneSide) {
      return const SizedBox.shrink();
    }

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
/// already reported by the card above, so a full-width gradient button
/// underneath was a second, louder statement of the same state; as a row it is
/// simply the thing you tap when the card says the link is down.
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
