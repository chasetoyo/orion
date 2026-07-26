import 'package:flutter/foundation.dart';

import 'geo_point.dart';

/// Where and how a path crossed a line.
///
/// [fraction] is how far along the moving segment the crossing happened, which
/// is what lets a caller interpolate the exact instant between two samples
/// rather than rounding to whichever one happened to be recorded next.
///
/// [side] is the sign of the 2D cross product of the line against the
/// direction of travel: `1` crossing one way, `-1` the other. Timing a lap
/// needs it — a car rolling back across start/finish in the paddock produces
/// an identical [fraction] to a flying lap, and only the sign tells them
/// apart. Post-hoc sector analysis over a completed lap doesn't, which is why
/// the original of this maths ignored it.
@immutable
class SegmentCrossing {
  const SegmentCrossing({required this.fraction, required this.side});

  final double fraction;
  final int side;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SegmentCrossing &&
          (other.fraction - fraction).abs() < 1e-9 &&
          other.side == side;

  @override
  int get hashCode => Object.hash((fraction * 1e9).round(), side);

  @override
  String toString() =>
      'SegmentCrossing(${fraction.toStringAsFixed(4)}, side: $side)';
}

/// Standard 2D segment-segment intersection, treating lat/lng as flat
/// coordinates.
///
/// The same assumption the track layout painter makes, and just as valid here:
/// this detects a topological crossing at track scale, it does not measure a
/// distance. Do not derive a length from [SegmentCrossing.fraction] without
/// projecting first — a degree of longitude is not a degree of latitude.
///
/// `a → b` is the moving segment (two consecutive positions); `c → d` is the
/// fixed line being crossed. Returns null when the segments are parallel or
/// don't meet within both their bounds.
SegmentCrossing? segmentCrossing({
  required GeoPoint a,
  required GeoPoint b,
  required GeoPoint c,
  required GeoPoint d,
}) {
  final double x1 = a.longitude, y1 = a.latitude;
  final double x2 = b.longitude, y2 = b.latitude;
  final double x3 = c.longitude, y3 = c.latitude;
  final double x4 = d.longitude, y4 = d.latitude;

  final double denominator = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4);
  if (denominator.abs() < 1e-12) return null;

  final double t =
      ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / denominator;
  final double u =
      ((x1 - x3) * (y1 - y2) - (y1 - y3) * (x1 - x2)) / denominator;

  if (t < 0 || t > 1 || u < 0 || u > 1) return null;

  // Cross product of the line's direction with the direction of travel. Its
  // sign is the side the path came from, and it cannot be zero here: a zero
  // means the two are parallel, which the denominator check already rejected.
  final double cross =
      (x4 - x3) * (y2 - y1) - (y4 - y3) * (x2 - x1);
  return SegmentCrossing(fraction: t, side: cross < 0 ? -1 : 1);
}
