import 'package:flutter/foundation.dart';

/// Acceleration read from a real accelerometer, in g.
///
/// Distinct from the app's GPS-derived figures on purpose. Derived values are
/// a differentiation of position — smooth, lagging, and blind to anything the
/// GPS rate cannot resolve — while these are measured at the sensor. Keeping
/// them a separate type means a sample that carries measured load can never be
/// silently confused with one that inferred it.
///
/// Axes follow the device's own convention: X front/back, Y right/left,
/// Z up/down, with Z reading about 1 g at rest because gravity is included.
@immutable
class MeasuredAcceleration {
  const MeasuredAcceleration({
    required this.longitudinalG,
    required this.lateralG,
    required this.verticalG,
  });

  /// Braking and acceleration. Negative under braking.
  final double longitudinalG;

  /// Cornering load.
  final double lateralG;

  /// Includes gravity, so roughly 1 at rest rather than 0.
  final double verticalG;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeasuredAcceleration &&
          other.longitudinalG == longitudinalG &&
          other.lateralG == lateralG &&
          other.verticalG == verticalG;

  @override
  int get hashCode => Object.hash(longitudinalG, lateralG, verticalG);

  @override
  String toString() =>
      'MeasuredAcceleration($longitudinalG, $lateralG, $verticalG)';
}
