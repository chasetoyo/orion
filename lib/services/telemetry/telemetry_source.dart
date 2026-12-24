import '../../core/result/app_failure.dart';
import '../../core/units/position_fix.dart';

/// Where a session's fixes come from.
enum TelemetrySourceKind {
  /// The phone's own GNSS: roughly 1 Hz, no accelerometer on this path, so
  /// cornering and braking load is differentiated from position.
  phone,

  /// A paired RaceBox: 25 Hz, with load measured at the sensor.
  raceBox,
}

/// The driver's standing choice of GPS source, independent of what is
/// actually paired or reachable right now.
///
/// Deliberately distinct from [PhoneGpsOverride] in `telemetry_providers.dart`:
/// this is persisted and answers "which receiver do I want", the override is
/// ephemeral and answers "not today, this one won't answer". A driver who
/// prefers the phone still sees [ReadyBlocker]-style trouble on their phone's
/// own permissions rather than being offered a RaceBox fallback that was never
/// wanted in the first place.
enum GpsSourcePreference { phone, raceBox }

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
  /// know that the phone needs location permission and a RaceBox needs a
  /// radio — it just refuses to start on a non-null answer.
  Future<AppFailure?> checkReady();

  /// Fixes as fast as the source produces them.
  ///
  /// **Ending the stream means the source is gone.** For the phone that never
  /// happens; for a RaceBox it means the link dropped, and the recorder is
  /// expected to leave a gap rather than substitute another source. Calling
  /// this again asks for the same device back.
  Stream<PositionFix> watch();
}
