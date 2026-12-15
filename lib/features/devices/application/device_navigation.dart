import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/api/models/api_device.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../presentation/device_detail_screen.dart';
import '../presentation/devices_screen.dart';
import '../presentation/pairing_screen.dart';
import '../presentation/widgets/bluetooth_gate.dart';
import 'devices_controller.dart';

/// The paired device behind [hardwareId], if the list has already been
/// loaded — the local pairing mirror only ever holds an id, never the full
/// [ApiDevice] a detail screen needs.
ApiDevice? findPairedDevice(WidgetRef ref, String hardwareId) {
  for (final ApiDevice device in ref.read(devicesControllerProvider).devices) {
    if (device.hardwareId == hardwareId) return device;
  }
  return null;
}

/// Opens the detail screen for the device paired as [hardwareId].
///
/// Fetches the device list first if it has not loaded yet — a screen reached
/// before the devices tab has ever been visited only knows the hardware id,
/// not the [ApiDevice] behind it. At a circuit that fetch fails, and the
/// fallback is the devices list itself: it fetches, it fails, and it says so,
/// rather than this pretending to know a device it never got.
Future<void> openPairedDeviceDetail(
  BuildContext context,
  WidgetRef ref,
  String hardwareId,
) async {
  final NavigatorState navigator = Navigator.of(context);

  ApiDevice? known = findPairedDevice(ref, hardwareId);
  if (known == null) {
    await ref.read(devicesControllerProvider.notifier).load();
    known = findPairedDevice(ref, hardwareId);
  }

  await navigator.push(
    known == null ? DevicesScreen.route() : DeviceDetailScreen.route(known),
  );
}

/// The hardware paired as [type], read from the local mirror rather than the
/// device list.
///
/// The mirror is what a session actually records from, it survives a failed
/// fetch, and it is the only answer available at a circuit — which is exactly
/// where a driver asks whether their logger is paired.
String? pairedHardwareIdOfType(WidgetRef ref, ApiDeviceType type) =>
    switch (type) {
      ApiDeviceType.raceBoxMini => ref.read(pairedRaceBoxProvider),
      ApiDeviceType.veepeak => ref.read(pairedObdAdapterProvider),
      ApiDeviceType.unknown => null,
    };

/// Everything a driver can do about one kind of hardware, behind one tap.
///
/// Paired means its detail screen — info, connect, disconnect, remove. Nothing
/// paired means the pairing flow, because a row about hardware that does not
/// exist yet has only one useful thing to offer.
Future<void> openDeviceOfType(
  BuildContext context,
  WidgetRef ref,
  ApiDeviceType type,
) async {
  final String? hardwareId = pairedHardwareIdOfType(ref, type);
  if (hardwareId != null) {
    await openPairedDeviceDetail(context, ref, hardwareId);
    return;
  }
  await pairDeviceOfType(context, ref, type);
}

/// Scans for [type] and adds whatever the driver pairs.
///
/// The radio is asked about first: putting a scan screen in front of someone
/// with Bluetooth off wastes the one decision they came to make.
///
/// Nothing is done with what the screen pops. The device was written to the
/// list, the cache and the pairing mirror by
/// [DevicesController.pairVerified] at the moment it was paired, several
/// screens ago — adopting it again here would only reopen the window where a
/// force-stop loses a pairing that really happened.
Future<void> pairDeviceOfType(
  BuildContext context,
  WidgetRef ref,
  ApiDeviceType type,
) async {
  final NavigatorState navigator = Navigator.of(context);
  if (!await ensureBluetoothReady(context, ref)) return;

  await navigator.push(PairingScreen.route(type));
}
