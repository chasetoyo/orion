import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/key_value_store.dart';
import '../../core/storage/storage_providers.dart';
import '../bluetooth/bluetooth_providers.dart';
import '../location/location_providers.dart';
import 'gps_device_telemetry_source.dart';
import 'paired_gps_device.dart';
import 'phone_telemetry_source.dart';
import 'telemetry_source.dart';

/// Where the driver's standing GPS source choice is remembered.
const String gpsSourcePreferenceKey = 'devices.gpsSourcePreference';

/// The driver's persisted choice between the phone and the paired device.
///
/// **The only say in which receiver is used.** "Use phone GPS" on the
/// getting-ready screen goes through here too, for that session alone
/// ([useForSession]): a receiver left at home today is not one given up. A
/// choice made in settings ends it, so choosing the device again always works.
///
/// With nothing ever chosen it follows the hardware: the logger if one is
/// paired — every driver who already had one before this preference
/// existed keeps recording from it without visiting a settings screen — and the
/// handset otherwise. The fallback matters beyond the recorder, which resolves
/// to the phone either way: the GPS screen shows the chosen source and nothing
/// else, so defaulting to a receiver nobody owns would greet a new driver with
/// an empty state instead of the fix their phone is already producing.
class GpsSourcePreferenceController extends Notifier<GpsSourcePreference> {
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  /// What this session uses instead of the remembered choice.
  GpsSourcePreference? _session;

  @override
  GpsSourcePreference build() {
    final GpsSourcePreference remembered = _remembered();
    return _session ?? remembered;
  }

  GpsSourcePreference _remembered() {
    final String? raw = ref
        .watch(keyValueStoreProvider)
        .getString(gpsSourcePreferenceKey);
    return switch (raw) {
      final String value when value == GpsSourcePreference.phone.stored =>
        GpsSourcePreference.phone,
      final String value when value == GpsSourcePreference.device.stored =>
        GpsSourcePreference.device,
      _ when ref.watch(pairedGpsDeviceProvider) != null =>
        GpsSourcePreference.device,
      _ => GpsSourcePreference.phone,
    };
  }

  /// Uses [value] until [endSession], without remembering it.
  void useForSession(GpsSourcePreference value) {
    _session = value;
    state = value;
  }

  void endSession() {
    if (_session == null) return;
    _session = null;
    ref.invalidateSelf();
  }

  Future<void> set(GpsSourcePreference value) async {
    if (value == state && _session == null) return;
    _session = null;
    state = value;
    await _prefs.setString(gpsSourcePreferenceKey, value.stored);
  }
}

final NotifierProvider<GpsSourcePreferenceController, GpsSourcePreference>
gpsSourcePreferenceProvider =
    NotifierProvider<GpsSourcePreferenceController, GpsSourcePreference>(
      GpsSourcePreferenceController.new,
      name: 'gpsSourcePreference',
    );

/// The device [telemetrySourceProvider] would actually hand a session, or
/// null while the phone is covering GPS: nothing paired, or the driver
/// chose the phone.
///
/// Split out so [gpsPreviewProvider] can watch the same device
/// [telemetrySourceProvider] resolved to without duplicating the
/// pairing/preference rule in a second place.
final Provider<PairedGpsDevice?> activeGpsDeviceProvider =
    Provider<PairedGpsDevice?>((Ref ref) {
      if (ref.watch(gpsSourcePreferenceProvider) !=
          GpsSourcePreference.device) {
        return null;
      }
      return ref.watch(pairedGpsDeviceProvider);
    }, name: 'activeGpsDevice');

/// The receiver the next session will record from, as a choice to compare
/// against: the preference, corrected for a device nobody has paired.
final Provider<GpsSourcePreference> gpsSourceInUseProvider =
    Provider<GpsSourcePreference>(
      (Ref ref) => ref.watch(activeGpsDeviceProvider) == null
          ? GpsSourcePreference.phone
          : GpsSourcePreference.device,
      name: 'gpsSourceInUse',
    );

/// The source behind one GPS device, or the phone for null.
final ProviderFamily<TelemetrySource, PairedGpsDevice?>
telemetrySourceForProvider = Provider.family<TelemetrySource, PairedGpsDevice?>(
  (Ref ref, PairedGpsDevice? device) {
    if (device == null) {
      return PhoneTelemetrySource(ref.watch(locationServiceProvider));
    }
    return GpsDeviceTelemetrySource(
      bluetooth: ref.watch(bluetoothServiceProvider),
      device: device,
    );
  },
  name: 'telemetrySourceFor',
);

/// The source the next session will record from.
///
/// **The GPS device if one is paired and chosen, the phone otherwise.** No
/// merging and no mid-session switching: the two differ by 10× or more in rate
/// and, for a RaceBox, by measured versus differentiated load, so a file stitched from both would carry two
/// incompatible halves with nothing to distinguish them.
final Provider<TelemetrySource> telemetrySourceProvider =
    Provider<TelemetrySource>(
      (Ref ref) => ref.watch(
        telemetrySourceForProvider(ref.watch(activeGpsDeviceProvider)),
      ),
      name: 'telemetrySource',
    );
