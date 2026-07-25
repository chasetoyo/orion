import '../../core/units/geo_point.dart';

/// Whether we may read the device's position, and if not, why.
///
/// The distinction matters to the UI: [denied] is worth asking about again,
/// [deniedForever] needs a trip to system settings, and [serviceDisabled] is
/// the user's location switch being off entirely.
enum LocationAvailability {
  granted,
  denied,
  deniedForever,
  serviceDisabled;

  bool get isGranted => this == LocationAvailability.granted;

  /// True when asking again could plausibly change the answer.
  bool get isRequestable => this == LocationAvailability.denied;
}

/// The app's entire dependency on device location.
///
/// Same rule as auth, http and media: `package:geolocator` is importable only
/// under `services/location/`. Tests override this with a fake and never touch
/// a platform channel.
abstract interface class LocationService {
  /// The current permission state, without prompting.
  Future<LocationAvailability> availability();

  /// Prompts if the system will allow it, and reports the resulting state.
  Future<LocationAvailability> request();

  /// The device's position, or null when it isn't available.
  ///
  /// Never throws and never returns a failure: a missing position is an
  /// ordinary outcome that the caller degrades around, not an error worth
  /// showing anybody.
  Future<GeoPoint?> current();
}
