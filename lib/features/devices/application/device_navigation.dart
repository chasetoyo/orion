import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/api/models/api_device.dart';
import '../presentation/add_gps_device_screen.dart';
import '../presentation/pairing_screen.dart';
import '../presentation/widgets/bluetooth_gate.dart';
import 'devices_controller.dart';

/// Starts pairing a GPS device, by asking whose it is.
Future<void> pairGpsDevice(BuildContext context, WidgetRef ref) =>
    _pair(context, ref, AddGpsDeviceScreen.route);

/// Starts pairing an OBD-II adapter. Straight into the scan: they are all one
/// kind of device, whatever is printed on them.
Future<void> pairObdAdapter(BuildContext context, WidgetRef ref) =>
    _pair(context, ref, () => PairingScreen.route(ApiDeviceType.veepeak));

/// The radio is asked about first: putting a scan screen in front of someone
/// with Bluetooth off wastes the one decision they came to make.
///
/// Nothing is done with what the screen pops. The device was written to the
/// list, the cache and the pairing mirror by
/// [DevicesController.pairVerified] at the moment it was paired — adopting it
/// again here would only reopen the window where a force-stop loses a pairing
/// that really happened.
Future<void> _pair(
  BuildContext context,
  WidgetRef ref,
  Route<Object?> Function() route,
) async {
  final NavigatorState navigator = Navigator.of(context);
  if (!await ensureBluetoothReady(context, ref)) return;
  await navigator.push(route());
}
