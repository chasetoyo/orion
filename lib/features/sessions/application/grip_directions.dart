import 'dart:math' as math;

import '../../../services/api/models/session_analysis.dart';

/// The eight ways a car can be loaded, clockwise from straight acceleration.
/// The order is the angle order Perseus measures sectors in.
enum GripDirection {
  power,
  powerRight,
  right,
  brakeRight,
  brake,
  brakeLeft,
  left,
  powerLeft;

  /// The wedge's centre, from straight acceleration toward the right.
  double get angleRad => index * math.pi / 4;
}

/// The g reached in each direction: the furthest of the server's sectors that
/// fall in it, indexed by [GripDirection].
List<double> gripByDirection(List<ApiGgSector> sectors) {
  final List<double> reached = List<double>.filled(
    GripDirection.values.length,
    0,
  );
  for (final ApiGgSector sector in sectors) {
    final int i = _directionAt(sector.angleRad).index;
    reached[i] = math.max(reached[i], sector.envelopeG);
  }
  return reached;
}

/// The direction a tap landed in, [dx] right and [dy] down of the centre.
GripDirection directionAtOffset(double dx, double dy) =>
    _directionAt(math.atan2(dx, -dy));

GripDirection _directionAt(double angleRad) =>
    GripDirection.values[(angleRad / (math.pi / 4)).round() %
        GripDirection.values.length];
