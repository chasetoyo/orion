import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/units/position_fix.dart';

/// Cornering and braking load in G, derived from GPS alone.
@immutable
class DerivedAcceleration {
  const DerivedAcceleration({
    required this.lateralG,
    required this.longitudinalG,
  });

  static const DerivedAcceleration zero = DerivedAcceleration(
    lateralG: 0,
    longitudinalG: 0,
  );

  /// Positive is a right-hand turn, negative a left. Perseus scores handling
  /// from the mean absolute change in this, so the sign matters less than the
  /// magnitude — but reporting it signed keeps the value honest for anything
  /// that later wants to draw it.
  final double lateralG;

  /// Positive under acceleration, negative under braking.
  final double longitudinalG;
}

/// Estimates cornering and braking load from two consecutive fixes.
///
/// **Derived, not measured.** The app has no accelerometer input — there is no
/// sensors package and no IMU plumbing — but Perseus computes a quarter of its
/// overall session score from `accel_y`, so uploading zeros would not be
/// neutral: it would score every session recorded by this app at zero for
/// handling and drag `score_overall` down accordingly. Deriving from GPS is
/// less accurate than an IMU and considerably more accurate than lying.
///
/// The physics is standard: a car turning at speed `v` while its heading
/// changes at `dθ/dt` radians per second is pulling `v · dθ/dt` laterally, and
/// its longitudinal load is `dv/dt`. Both come back in G.
///
/// Returns [DerivedAcceleration.zero] when the pair can't support an estimate
/// — no speed or heading reported, no time between them, or a heading that is
/// meaningless because the car is barely moving.
DerivedAcceleration derivedAcceleration({
  required PositionFix previous,
  required PositionFix current,
}) {
  final double? speed = current.speedMph;
  final double? previousSpeed = previous.speedMph;
  if (speed == null || previousSpeed == null) return DerivedAcceleration.zero;

  final double seconds =
      current.timestamp.difference(previous.timestamp).inMicroseconds / 1e6;
  if (seconds <= 0) return DerivedAcceleration.zero;

  final double speedMs = speed * _metresPerSecondPerMph;
  final double previousSpeedMs = previousSpeed * _metresPerSecondPerMph;

  final double longitudinal = (speedMs - previousSpeedMs) / seconds / _gravity;

  double lateral = 0;
  final double? heading = current.heading;
  final double? previousHeading = previous.heading;
  // Below walking pace a reported heading is noise — a stationary phone
  // swings through tens of degrees a second — and multiplying it by even a
  // small speed invents cornering that never happened.
  if (heading != null &&
      previousHeading != null &&
      speedMs >= _minimumSpeedForHeadingMs) {
    final double turnRate =
        _headingDeltaRadians(previousHeading, heading) / seconds;
    lateral = speedMs * turnRate / _gravity;
  }

  return DerivedAcceleration(lateralG: lateral, longitudinalG: longitudinal);
}

const double _gravity = 9.80665;
const double _metresPerSecondPerMph = 0.44704;

/// About 4.5 mph.
const double _minimumSpeedForHeadingMs = 2;

/// Signed change in heading, in radians, taking the short way round.
///
/// Without the wrap, a car crossing north reads as a 359° turn in one sample
/// and produces an absurd lateral load exactly where the trace is straightest.
double _headingDeltaRadians(double from, double to) {
  double degrees = (to - from) % 360;
  if (degrees > 180) degrees -= 360;
  if (degrees < -180) degrees += 360;
  return degrees * math.pi / 180;
}
