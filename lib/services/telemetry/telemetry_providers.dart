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

/// Records from the phone even though a RaceBox is paired.
///
/// The driver's escape hatch, not a preference: a logger that is flat, asleep
/// or left in the other car would otherwise block every session behind hardware
/// that is not going to answer today. Deliberately **not persisted** — the
/// choice is about this afternoon, and a phone that quietly kept recording at
/// 1 Hz next weekend because of a decision made a month ago would be far worse
/// than asking again.
///
/// Resets whenever the paired logger changes, since pairing a different device
/// is a fresh decision about a different piece of hardware.
class PhoneGpsOverride extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(pairedRaceBoxProvider);
    return false;
  }

  void set({required bool value}) {
    if (value == state) return;
    state = value;
  }
}

final NotifierProvider<PhoneGpsOverride, bool> phoneGpsOverrideProvider =
    NotifierProvider<PhoneGpsOverride, bool>(
      PhoneGpsOverride.new,
      name: 'phoneGpsOverride',
    );

/// Where the driver's standing GPS source choice is remembered.
const String gpsSourcePreferenceKey = 'devices.gpsSourcePreference';

/// The driver's persisted choice between the phone and a paired RaceBox.
///
/// With nothing ever chosen it follows the hardware: the logger if one is
/// paired — every driver who already had a RaceBox before this preference
/// existed keeps recording from it without visiting a settings screen — and the
/// handset otherwise. The fallback matters beyond the recorder, which resolves
/// to the phone either way: the GPS screen shows the chosen source and nothing
/// else, so defaulting to a receiver nobody owns would greet a new driver with
/// an empty state instead of the fix their phone is already producing.
class GpsSourcePreferenceController extends Notifier<GpsSourcePreference> {
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  GpsSourcePreference build() {
    final String? raw = ref
        .watch(keyValueStoreProvider)
        .getString(gpsSourcePreferenceKey);
    return switch (raw) {
      final String value when value == GpsSourcePreference.phone.name =>
        GpsSourcePreference.phone,
      final String value when value == GpsSourcePreference.raceBox.name =>
        GpsSourcePreference.raceBox,
      _ when ref.watch(pairedRaceBoxProvider) != null =>
        GpsSourcePreference.raceBox,
      _ => GpsSourcePreference.phone,
    };
  }

  Future<void> set(GpsSourcePreference value) async {
    if (value == state) return;
    state = value;
    await _prefs.setString(gpsSourcePreferenceKey, value.name);
  }
}

final NotifierProvider<GpsSourcePreferenceController, GpsSourcePreference>
gpsSourcePreferenceProvider =
    NotifierProvider<GpsSourcePreferenceController, GpsSourcePreference>(
      GpsSourcePreferenceController.new,
      name: 'gpsSourcePreference',
    );

/// The RaceBox [telemetrySourceProvider] would actually hand a session, or
/// null while the phone is covering GPS — pairing cleared or the driver's own
/// override.
///
/// Split out so [gpsPreviewProvider] can watch the same hardware id
/// [telemetrySourceProvider] resolved to without duplicating the
/// pairing/override rule in a second place.
final Provider<String?> activeRaceBoxIdProvider = Provider<String?>((Ref ref) {
  if (ref.watch(phoneGpsOverrideProvider)) return null;
  if (ref.watch(gpsSourcePreferenceProvider) != GpsSourcePreference.raceBox) {
    return null;
  }
  return ref.watch(pairedRaceBoxProvider);
}, name: 'activeRaceBoxId');

/// The source the next session will record from.
///
/// **A RaceBox if one is paired, the phone otherwise.** No merging and no
/// mid-session switching: the two differ by 25× in rate and by measured
/// versus differentiated load, so a file stitched from both would carry two
/// incompatible halves with nothing to distinguish them.
final Provider<TelemetrySource> telemetrySourceProvider =
    Provider<TelemetrySource>((Ref ref) {
      final String? raceBox = ref.watch(activeRaceBoxIdProvider);

      if (raceBox == null) {
        return PhoneTelemetrySource(ref.watch(locationServiceProvider));
      }
      return RaceBoxTelemetrySource(
        bluetooth: ref.watch(bluetoothServiceProvider),
        hardwareId: raceBox,
      );
    }, name: 'telemetrySource');
