import '../../core/units/geo_point.dart';
import '../../core/units/position_fix.dart';

/// Whether we may read the device's position, and if not, why.
///
/// The distinction matters to the UI: [denied] is worth asking about again,
/// [deniedForever] needs a trip to system settings, and [serviceDisabled] is
/// the user's location switch being off entirely.
///
/// The two granted tiers are not interchangeable. Sorting the track list by
/// distance is happy with [grantedWhileInUse]; recording a session with the
/// phone locked in a cradle is not, and needs [grantedAlways]. Collapsing them
/// would leave the timer discovering the difference only once the screen
/// turned off and the fixes stopped.
enum LocationAvailability {
  grantedAlways,
  grantedWhileInUse,
  denied,
  deniedForever,
  serviceDisabled;

  /// Enough to read a position at all.
  bool get isGranted =>
      this == LocationAvailability.grantedAlways ||
      this == LocationAvailability.grantedWhileInUse;

  /// Enough to keep recording once the app is backgrounded or the screen
  /// locks.
  bool get allowsBackground => this == LocationAvailability.grantedAlways;

  /// True when asking again could plausibly change the answer.
  ///
  /// [grantedWhileInUse] counts: on both platforms the background tier is a
  /// second, separate prompt that can only be raised after the first is
  /// granted.
  bool get isRequestable =>
      this == LocationAvailability.denied ||
      this == LocationAvailability.grantedWhileInUse;
}

/// The app's entire dependency on device location.
///
/// Same rule as auth, http and media: `package:geolocator` is importable only
/// under `services/location/`. Tests override this with a fake and never touch
/// a platform channel.
abstract interface class LocationService {
  /// The current permission state, without prompting.
  Future<LocationAvailability> availability();

  /// Prompts for foreground access if the system will allow it, and reports
  /// the resulting state.
  Future<LocationAvailability> request();

  /// Prompts for the background tier.
  ///
  /// Both platforms require foreground permission first and will silently
  /// refuse otherwise, so implementations must escalate rather than ask cold.
  Future<LocationAvailability> requestAlways();

  /// The device's position, or null when it isn't available.
  ///
  /// Cheap and approximate — a cached fix is fine. Never throws and never
  /// returns a failure: a missing position is an ordinary outcome that the
  /// caller degrades around, not an error worth showing anybody.
  Future<GeoPoint?> current();

  /// Every fix the platform can give, as fast as it can give it.
  ///
  /// The opposite trade to [current] in every respect: highest accuracy, no
  /// distance filter, no cached fixes, GPS radio lit. Deliberately unthrottled
  /// — an external receiver feeding the platform at 10 Hz is recorded at
  /// 10 Hz, an internal one at ~1 Hz, with no mode switch and nothing to
  /// configure.
  ///
  /// Listening starts the hardware; cancelling stops it. Nothing else does.
  Stream<PositionFix> watch();

  /// Sends the driver to this app's entry in system settings.
  ///
  /// The only way out of [LocationAvailability.deniedForever] — neither
  /// platform will show a permission prompt again once denied twice.
  Future<void> openAppSettings();

  /// Sends the driver to the device's location-services toggle.
  ///
  /// Separate from [openAppSettings]: [LocationAvailability.serviceDisabled]
  /// is the whole device's GPS being off, which no per-app permission screen
  /// can fix.
  Future<void> openLocationSettings();
}
