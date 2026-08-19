import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/api/models/api_device.dart';
import '../presentation/device_detail_screen.dart';
import '../presentation/devices_screen.dart';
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
