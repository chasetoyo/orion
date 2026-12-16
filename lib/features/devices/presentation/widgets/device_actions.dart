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
import '../../../../services/obd/obd_providers.dart';
import '../../../../services/telemetry/telemetry_providers.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/device_connection_controller.dart';
import '../../application/devices_controller.dart';
import '../device_info_screen.dart';
import '../pairing_screen.dart';
import 'bluetooth_gate.dart';
import 'device_action_row.dart';

/// Everything a driver can do about one paired device: read it, reach it,
/// or let it go.
///
/// Lives in its own widget because it is needed in three places now — the
/// device's own screen, and the GPS and OBD-II settings screens, which each
/// absorbed the hardware they are about. Three copies of "unpair this, but only
/// after the server agrees" is exactly the kind of thing that drifts.
class DeviceActions extends ConsumerWidget {
  const DeviceActions({required this.device, this.onRemoved, super.key});

  final ApiDevice device;

  /// Run once the device is really gone. A screen that exists *because* of this
  /// device leaves; one that merely contains it stays and redraws.
  final VoidCallback? onRemoved;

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
            child: RlNotice(message: strings.devicesRemoveFailed),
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
              icon: Icons.bluetooth_searching_rounded,
              label: strings.devicesRepairAction,
              onTap: () => _repair(context, ref),
            ),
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

  /// Unpair, then scan for the same kind of hardware. For a device that has
  /// stopped answering and needs a fresh start rather than a removal.
  Future<void> _repair(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRepairSheetTitle,
      message: strings.devicesRepairSheetBody(device.deviceName),
      confirmLabel: strings.devicesRepairConfirm,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true) return;

    final DeviceRemoval removal = await ref
        .read(devicesControllerProvider.notifier)
        .remove(device);
    if (!removal.didRemove) return;

    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);
    onRemoved?.call();
    // The navigator was read before the awaits: this widget may be gone by
    // now, when the screen that held it left with the device.
    unawaited(navigator.push(PairingScreen.route(device.deviceType)));
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRemoveSheetTitle,
      message: strings.devicesRemoveSheetBody(device.deviceName),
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
    onRemoved?.call();
  }
}

/// The same actions, for a screen that knows only what kind of hardware it is
/// about.
///
/// The GPS and OBD-II screens are named after an input, not a device: they read
/// the local pairing mirror, which holds a hardware id and nothing else. The
/// list has to be fetched to turn that into an [ApiDevice] — unpairing is a
/// server call keyed by the row's id, and the info screen has nothing to show
/// without one.
///
/// The fetch happens on first build rather than in the parent, so a driver who
/// never opens these screens never pays for it.
class PairedDeviceActions extends ConsumerStatefulWidget {
  const PairedDeviceActions({required this.type, super.key});

  final ApiDeviceType type;

  @override
  ConsumerState<PairedDeviceActions> createState() =>
      _PairedDeviceActionsState();
}

class _PairedDeviceActionsState extends ConsumerState<PairedDeviceActions> {
  @override
  void initState() {
    super.initState();
    // Post-frame rather than inline: the endpoint needs a bearer token, and a
    // provider must not be written to during another widget's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(devicesControllerProvider).hasLoaded) return;
      unawaited(ref.read(devicesControllerProvider.notifier).load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? hardwareId = switch (widget.type) {
      ApiDeviceType.raceBoxMini => ref.watch(pairedRaceBoxProvider),
      ApiDeviceType.veepeak => ref.watch(pairedObdAdapterProvider),
      ApiDeviceType.unknown => null,
    };
    if (hardwareId == null) return const SizedBox.shrink();

    final DevicesState devices = ref.watch(devicesControllerProvider);
    final ApiDevice? device = devices.devices
        .where((ApiDevice d) => d.hardwareId == hardwareId)
        .firstOrNull;

    // Paired according to the phone, unknown to us according to the server —
    // which at a circuit means the fetch failed, not that the device is gone.
    // Say why rather than quietly offering nothing.
    if (device == null) {
      if (devices.failure case final AppFailure failure) {
        return RlNotice(message: failure.describe(context.strings));
      }
      return const SizedBox.shrink();
    }

    return DeviceActions(device: device);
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
