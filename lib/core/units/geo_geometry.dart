import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'geo_point.dart';
import 'measurements.dart';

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
  final double cross = (x4 - x3) * (y2 - y1) - (y4 - y3) * (x2 - x1);
  return SegmentCrossing(fraction: t, side: cross < 0 ? -1 : 1);
}

/// Shortest distance from [point] to the segment `a → b`.
///
/// Projects into local metres first, unlike [segmentCrossing], which works in
/// raw degrees because a topological crossing doesn't care about scale. A
/// distance does: at Summit Point a degree of longitude is about 77% of a
/// degree of latitude, so measuring in degrees would report the car nearer the
/// line than it is by however much of the gap runs east-west.
///
/// Flat-earth over the tens of metres this is asked about, which is exact
/// enough that the curvature term is far below GPS noise.
Distance distanceToSegment({
  required GeoPoint point,
  required GeoPoint a,
  required GeoPoint b,
}) {
  // Metres per degree of latitude on the same sphere [haversineBetween] uses,
  // with longitude foreshortened by the local cosine.
  const double metresPerDegreeLat = 6371008.8 * math.pi / 180;
  final double metresPerDegreeLng =
      metresPerDegreeLat * math.cos(point.latitude * math.pi / 180);

  // Origin at [point], so the answer is just the length of the closest offset.
  final double ax = (a.longitude - point.longitude) * metresPerDegreeLng;
  final double ay = (a.latitude - point.latitude) * metresPerDegreeLat;
  final double bx = (b.longitude - point.longitude) * metresPerDegreeLng;
  final double by = (b.latitude - point.latitude) * metresPerDegreeLat;

  final double dx = bx - ax;
  final double dy = by - ay;
  final double lengthSquared = dx * dx + dy * dy;

  // A start line stored as a single repeated point is degenerate but not
  // impossible, and dividing by its length would be a NaN on screen.
  if (lengthSquared < 1e-9) {
    return Distance.fromMetres(math.sqrt(ax * ax + ay * ay));
  }

  // Clamped, so a car alongside the line rather than in front of it measures
  // to the nearest end instead of to the infinite extension of it.
  final double t = (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0);
  final double cx = ax + t * dx;
  final double cy = ay + t * dy;
  return Distance.fromMetres(math.sqrt(cx * cx + cy * cy));
}
