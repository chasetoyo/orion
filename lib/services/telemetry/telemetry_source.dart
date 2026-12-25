import '../../core/result/app_failure.dart';
import '../../core/units/position_fix.dart';

/// Where a session's fixes come from.
enum TelemetrySourceKind {
  /// The phone's own GNSS: roughly 1 Hz, no accelerometer on this path, so
  /// cornering and braking load is differentiated from position.
  phone,

  /// A paired GPS device: 10 Hz or better, and from a RaceBox with load
  /// measured at the sensor.
  gpsDevice,
}

/// The driver's standing choice of GPS source, independent of what is
/// actually paired or reachable right now.
///
/// A driver who prefers the phone still sees [ReadyBlocker]-style trouble on their phone's
/// own permissions rather than being offered a device fallback that was never
/// wanted in the first place.
enum GpsSourcePreference {
  phone('phone'),

  /// The paired GPS device, whichever make it is.
  device('raceBox');

  const GpsSourcePreference(this.stored);

  /// What is written to disk. Fixed: `raceBox` predates every other device, and
  /// changing it would drop the choice on every phone that has made one.
  final String stored;
}

/// A stream of position fixes for the lap timer to record.
///
/// One method, deliberately. The recorder does not care which device is
/// talking, only that fixes arrive — so adding a source is a new
/// implementation rather than a branch inside the recorder.
abstract interface class TelemetrySource {
  TelemetrySourceKind get kind;

  /// Whatever must be true before [watch] can produce anything, or null when
  /// the source is ready.
  ///
  /// Each source owns its own precondition so the recorder does not have to
  /// know that the phone needs location permission and a device needs a
  /// radio — it just refuses to start on a non-null answer.
  Future<AppFailure?> checkReady();

  /// Fixes as fast as the source produces them.
  ///
  /// **Ending the stream means the source is gone.** For the phone that never
  /// happens; for a device it means the link dropped, and the recorder is
  /// expected to leave a gap rather than substitute another source. Calling
  /// this again asks for the same device back.
  Stream<PositionFix> watch();
}
