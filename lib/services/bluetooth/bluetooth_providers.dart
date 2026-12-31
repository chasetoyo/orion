// Reached through elm327_obd_bluetooth, which re-exports ble_core. Depending
// on ble_core directly would declare the same package from the same repo
// under a second identity — a branch ref here against the commit ref pub
// derives for the transitive copy — which pub refuses to unify.
// `hide` because `ble_core` now publishes a DeviceInformation of its own and
// this file names Orion's. Nothing above the service boundary should ever see
// Spring's; the mapping happens in `spring/spring_bluetooth_service.dart`.
import 'package:elm327_obd_bluetooth/elm327_obd_bluetooth.dart'
    hide DeviceInformation;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bluetooth_service.dart';
import 'device_battery.dart';
import 'device_gps_signal.dart';
import 'device_information.dart';
import 'device_link.dart';
import 'spring/spring_bluetooth_service.dart';

/// **The swap point.** Overridden in tests with a fake, so no widget test ever
/// reaches a platform channel.
///
/// This is the one line that names Spring. Replacing it — with a different BLE
/// library, or a mock radio for a simulator build — changes nothing above.
final Provider<BluetoothService> bluetoothServiceProvider =
    Provider<BluetoothService>((Ref ref) {
      final BluetoothService service = SpringBluetoothService(
        FlutterBluePlusBackend(),
      );
      // A scan or an open link outlives the widget that started it, so the
      // radio has to be released with the provider rather than with a screen.
      ref.onDispose(service.dispose);
      return service;
    }, name: 'bluetoothService');

/// Live link state for every device this app is connected to, keyed by
/// hardware identifier.
///
/// Seeded with the current map so the first build of a device card has an
/// answer rather than a loading state — the list itself is already waiting on
/// the network, and a second spinner inside each row would be noise.
final StreamProvider<Map<String, DeviceLinkState>> deviceLinkStatesProvider =
    StreamProvider<Map<String, DeviceLinkState>>((Ref ref) {
      return ref.watch(bluetoothServiceProvider).linkStates();
    }, name: 'deviceLinkStates');

/// Whether the car behind each linked OBD adapter is answering. Same absence
/// convention as [deviceBatteryProvider].
final StreamProvider<Map<String, bool>> carAnswersProvider =
    StreamProvider<Map<String, bool>>((Ref ref) {
      return ref.watch(bluetoothServiceProvider).carAnswers();
    }, name: 'carAnswers');

/// Battery level for every connected device that reports one, keyed by
/// hardware identifier.
///
/// Sparse on purpose: a device with no entry is one that has never told us,
/// which is not the same as one that is empty. Read it as a nullable lookup
/// and show nothing when it comes back null.
final StreamProvider<Map<String, DeviceBattery>> deviceBatteryProvider =
    StreamProvider<Map<String, DeviceBattery>>((Ref ref) {
      return ref.watch(bluetoothServiceProvider).batteryLevels();
    }, name: 'deviceBattery');

/// GPS signal for every connected device that reports one, keyed by hardware
/// identifier. Same absence convention as [deviceBatteryProvider].
final StreamProvider<Map<String, DeviceGpsSignal>> deviceGpsSignalProvider =
    StreamProvider<Map<String, DeviceGpsSignal>>((Ref ref) {
      return ref.watch(bluetoothServiceProvider).gpsSignals();
    }, name: 'deviceGpsSignal');

/// What each device published about itself, keyed by hardware identifier.
///
/// Not a reading: read once off the standby link and kept across a disconnect,
/// because a firmware revision does not stop being true when the device goes
/// out of range. Same sparse lookup as the two above — null means the device
/// has not answered yet.
final StreamProvider<Map<String, DeviceInformation>> deviceInformationProvider =
    StreamProvider<Map<String, DeviceInformation>>((Ref ref) {
      return ref.watch(bluetoothServiceProvider).deviceInformation();
    }, name: 'deviceInformation');

/// The radio and permission state, for the screens that must explain
/// themselves before scanning.
///
/// Re-read on every resume, for the same reason as `locationAvailability`: the
/// radio is switched on somewhere this app cannot see — Control Centre, the
/// quick settings shade, the system settings app — and none of those call back
/// when it happens. Returning to Orion is the only signal there is, and without
/// it the pre-flight card keeps reporting a radio that has been on for a minute.
final FutureProvider<BluetoothAvailability> bluetoothAvailabilityProvider =
    FutureProvider<BluetoothAvailability>((Ref ref) {
      final AppLifecycleListener listener = AppLifecycleListener(
        onResume: ref.invalidateSelf,
      );
      ref.onDispose(listener.dispose);
      return ref.watch(bluetoothServiceProvider).availability();
    }, name: 'bluetoothAvailability');
