import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/key_value_store.dart';
import '../../core/storage/storage_providers.dart';
import '../bluetooth/bluetooth_providers.dart';
import '../location/location_providers.dart';
import 'phone_telemetry_source.dart';
import 'racebox_telemetry_source.dart';
import 'telemetry_source.dart';

/// Where the hardware id of the driver's RaceBox is remembered.
///
/// Persisted rather than read from the devices endpoint at session start,
/// because a session starts at a track and a track is exactly where there is
/// no signal. Asking the network which devices are paired would fall back to
/// the phone for a driver with a RaceBox sitting on the dash.
const String pairedRaceBoxKey = 'devices.raceBoxHardwareId';

/// Remembers, or forgets, which RaceBox the account has paired.
///
/// Written whenever the devices list is loaded or changed, so the value
/// tracks the server without the recorder ever having to ask it.
Future<void> rememberPairedRaceBox(
  KeyValueStore store,
  String? hardwareId,
) async {
  if (hardwareId == null) {
    await store.remove(pairedRaceBoxKey);
    return;
  }
  await store.setString(pairedRaceBoxKey, hardwareId);
}

/// The RaceBox a session will record from, or null when there is none.
///
/// A provider rather than a bare `store.getString`, and the distinction is
/// load-bearing: [KeyValueStore] is mutated in place, so nothing that merely
/// reads it ever hears about a change. Pairing a device wrote the key and left
/// every reader showing "no RaceBox" until the app was restarted. Invalidating
/// this is how a fresh pairing reaches the screen — see
/// `DevicesController._rememberDevices`.
final Provider<String?> pairedRaceBoxProvider = Provider<String?>((Ref ref) {
  final String? id = ref
      .watch(keyValueStoreProvider)
      .getString(pairedRaceBoxKey);
  return id == null || id.isEmpty ? null : id;
}, name: 'pairedRaceBox');

/// The source the next session will record from.
///
/// **A RaceBox if one is paired, the phone otherwise.** No merging and no
/// mid-session switching: the two differ by 25× in rate and by measured
/// versus differentiated load, so a file stitched from both would carry two
/// incompatible halves with nothing to distinguish them.
final Provider<TelemetrySource> telemetrySourceProvider =
    Provider<TelemetrySource>((Ref ref) {
      final String? raceBox = ref.watch(pairedRaceBoxProvider);

      if (raceBox == null) {
        return PhoneTelemetrySource(ref.watch(locationServiceProvider));
      }
      return RaceBoxTelemetrySource(
        bluetooth: ref.watch(bluetoothServiceProvider),
        hardwareId: raceBox,
      );
    }, name: 'telemetrySource');
