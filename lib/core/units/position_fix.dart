import 'package:flutter/foundation.dart';

import 'geo_point.dart';
import 'measured_acceleration.dart';
import 'measurements.dart';

/// One reading from the device's location provider.
///
/// [GeoPoint] alone answers "where is the phone", which is all the track list
/// ever needed. Timing a lap needs the rest: [accuracyM] to decide whether a
/// fix is trustworthy enough to detect a line crossing, [speedMph] to reject
/// crossings made at walking pace, [heading] to derive cornering load, and
/// [timestamp] because the *provider's* clock is the authority on when the car
/// was somewhere — not when Dart happened to be handed the reading.
///
/// Every field except [position] and [timestamp] is optional, because a
/// provider genuinely may not supply them: an indoor fix has no speed, and a
/// stationary one has no meaningful heading.
@immutable
class PositionFix {
  const PositionFix({
    required this.position,
    required this.timestamp,
    this.accuracyM,
    this.altitudeM,
    this.speedMph,
    this.heading,
    this.acceleration,
    this.satellites,
  });

  final GeoPoint position;

  /// From the location provider, not `DateTime.now()`. A fix can be delivered
  /// late, or replayed from a cache, and using arrival time would smear lap
  /// boundaries by however long the platform sat on it.
  final DateTime timestamp;

  /// Horizontal accuracy radius. Larger is worse.
  final double? accuracyM;

  final double? altitudeM;

  /// Ground speed. Named in mph because that is the unit the API stores and
  /// the unit the backend's scoring assumes; display still goes through
  /// [Speed] and the user's [UnitSystem].
  final double? speedMph;

  /// Degrees clockwise from true north.
  final double? heading;

  /// Load measured by the source's own accelerometer, when it has one.
  ///
  /// Null for the phone, which has no IMU on this path — the lap timer
  /// differentiates position instead. Non-null from an external logger, and
  /// then it is strictly better: measured at the sensor rather than inferred
  /// from a 1 Hz position, so it catches a kerb strike or a lock-up that
  /// differentiation smooths away entirely.
  final MeasuredAcceleration? acceleration;

  /// How many satellites the receiver used for this solution.
  ///
  /// Null from the phone, and that is a platform limit rather than an
  /// oversight: neither Core Location nor Android's fused provider hands an
  /// app a space-vehicle count through geolocator. An external logger reports
  /// it, so the readout appears for a RaceBox and is simply absent otherwise —
  /// never zero, which would read as "no satellites" rather than "not said".
  final int? satellites;

  double get latitude => position.latitude;

  double get longitude => position.longitude;

  /// True when this fix is precise enough to decide a line crossing.
  ///
  /// A fix with a 60 m error can put the car on the wrong side of a 25 m
  /// start line, so these are excluded from *detection* — but never from
  /// *recording*, since the trace is still the best account of where the car
  /// went.
  bool isAccurateWithin(Distance limit) {
    final double? accuracy = accuracyM;
    // An unreported accuracy is treated as usable: some providers omit it
    // entirely, and refusing to time a lap on those would be worse than
    // trusting a fix that might be poor.
    if (accuracy == null) return true;
    return accuracy <= limit.metres;
  }

  @override
  String toString() =>
      'PositionFix($position @ ${timestamp.toIso8601String()}, '
      '${speedMph?.toStringAsFixed(1) ?? '?'} mph, '
      '±${accuracyM?.toStringAsFixed(1) ?? '?'} m)';
}
