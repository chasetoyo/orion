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

  /// Under power most cars run out of engine before grip, so a short wedge
  /// there says nothing about the driver.
  bool get isDriverLimited => switch (this) {
    power || powerRight || powerLeft => false,
    _ => true,
  };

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

/// How much of the measured driving fell in each direction, 0–1, indexed by
/// [GripDirection].
List<double> timeShareByDirection(List<ApiGgSector> sectors) {
  final List<double> share = List<double>.filled(
    GripDirection.values.length,
    0,
  );
  int total = 0;
  for (final ApiGgSector sector in sectors) {
    total += sector.sampleCount;
    share[_directionAt(sector.angleRad).index] += sector.sampleCount;
  }
  if (total == 0) return share;
  return <double>[for (final double samples in share) samples / total];
}

/// The direction a tap landed in, [dx] right and [dy] down of the centre.
GripDirection directionAtOffset(double dx, double dy) =>
    _directionAt(math.atan2(dx, -dy));

GripDirection _directionAt(double angleRad) =>
    GripDirection.values[(angleRad / (math.pi / 4)).round() %
        GripDirection.values.length];

/// The direction worth working on, or null when there is nothing honest to
/// name: the axes aren't the car's, there is no peak to compare with, or every
/// direction already gets within a fifth of it.
GripDirection? weakestGrip(ApiSessionGg gg) {
  final double? peak = gg.measuredPeakG;
  if (!gg.aligned || peak == null) return null;

  final List<double> reached = gripByDirection(gg.sectors);
  final GripDirection weakest = GripDirection.values
      .where((GripDirection d) => d.isDriverLimited)
      .reduce(
        (GripDirection a, GripDirection b) =>
            reached[b.index] < reached[a.index] ? b : a,
      );
  return reached[weakest.index] < peak * 0.8 ? weakest : null;
}
