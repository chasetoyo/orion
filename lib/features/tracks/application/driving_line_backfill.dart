import 'dart:math' as math;

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/track_geometry.dart';

/// Turning a driven lap into the drawing of a track.
///
/// **The shape of a track is a by-product of driving it.** Nothing in the
/// editor asks for one: what a driver places is timing lines, and a lap's own
/// GPS trace is a better outline than anyone could tap out on a phone. So a
/// configuration authored this morning has no `sample_driving_line` until it
/// has been driven once, and this is what fills it in.
///
/// Two steps, and both matter. A lap at 10 Hz is thousands of fixes, almost
/// all of them redundant on a straight; Ramer–Douglas–Peucker throws those
/// away and keeps the ones that describe the corners. What survives is then
/// given Catmull-Rom handles, because the renderer draws cubic segments and a
/// polygon through forty points reads as a polygon.
abstract final class DrivingLineBackfill {
  /// What the renderer wants to draw and what the wire can carry. Below the
  /// floor the outline is a scribble; above the ceiling every extra vertex is
  /// bytes on a paddock connection buying detail nobody can see at row-icon
  /// size.
  static const int minPoints = 40;
  static const int maxPoints = 80;

  /// Where the search for a tolerance starts, in metres. Roughly the width of
  /// a circuit, which is the scale at which a wobble stops being a corner.
  static const double _startTolerance = 2;

  /// Ten doublings from two metres is a kilometre. Nothing survives that on a
  /// circuit, so it is a bound on the loop rather than a real limit.
  static const int _maxRefinements = 10;

  /// A path through [points], or null when there is not enough of a lap to
  /// describe anything.
  ///
  /// [closed] is true when the lap ends where it began — a circuit — and false
  /// for a hill climb or a point-to-point stage, where joining the last fix
  /// back to the first would draw a road that does not exist.
  static TrackPath? pathFrom(List<GeoPoint> points, {required bool closed}) {
    if (points.length < 2) return null;

    final List<GeoPoint> simplified = simplify(points);
    if (simplified.length < 2) return null;

    return TrackPath(points: _withHandles(simplified, closed), closed: closed);
  }

  /// Ramer–Douglas–Peucker, with the tolerance chosen to land inside
  /// [minPoints]..[maxPoints].
  ///
  /// The tolerance is searched rather than fixed because a two-mile circuit
  /// and a car park autocross are two orders of magnitude apart, and one
  /// number cannot be right for both. Coarsening until the count fits is the
  /// cheap direction: each pass is linear and there are never many of them.
  static List<GeoPoint> simplify(List<GeoPoint> points) {
    if (points.length <= minPoints) return points;

    // Metres from the first fix, so a perpendicular distance means metres
    // rather than degrees — which off the equator are not the same thing in
    // both axes.
    final _LocalPlane plane = _LocalPlane.around(points.first);
    final List<_Point> projected = <_Point>[
      for (final GeoPoint point in points) plane.project(point),
    ];

    double tolerance = _startTolerance;
    List<int> kept = _rdp(projected, tolerance);

    for (int i = 0; i < _maxRefinements && kept.length > maxPoints; i++) {
      tolerance *= 2;
      kept = _rdp(projected, tolerance);
    }

    // Still too many after every doubling, or too few once it fits: take what
    // is there. A drawing slightly off the target band beats no drawing.
    return <GeoPoint>[for (final int index in kept) points[index]];
  }

  /// The indices RDP keeps, always including both ends.
  static List<int> _rdp(List<_Point> points, double tolerance) {
    final List<bool> keep = List<bool>.filled(points.length, false);
    keep[0] = true;
    keep[points.length - 1] = true;

    // An explicit stack rather than recursion: a lap is tens of thousands of
    // fixes, and the worst case for this split is one level per point.
    final List<(int, int)> pending = <(int, int)>[(0, points.length - 1)];
    while (pending.isNotEmpty) {
      final (int first, int last) = pending.removeLast();
      if (last <= first + 1) continue;

      double worst = 0;
      int worstAt = -1;
      for (int i = first + 1; i < last; i++) {
        final double distance = _perpendicular(
          points[i],
          points[first],
          points[last],
        );
        if (distance > worst) {
          worst = distance;
          worstAt = i;
        }
      }

      if (worstAt < 0 || worst <= tolerance) continue;
      keep[worstAt] = true;
      pending
        ..add((first, worstAt))
        ..add((worstAt, last));
    }

    return <int>[
      for (int i = 0; i < points.length; i++)
        if (keep[i]) i,
    ];
  }

  static double _perpendicular(_Point point, _Point a, _Point b) {
    final double dx = b.x - a.x;
    final double dy = b.y - a.y;
    final double lengthSquared = dx * dx + dy * dy;

    // A and B in the same place: every point's distance is to that spot.
    if (lengthSquared < 1e-9) {
      return math
          .sqrt(math.pow(point.x - a.x, 2) + math.pow(point.y - a.y, 2))
          .toDouble();
    }

    final double area =
        ((b.x - a.x) * (a.y - point.y) - (a.x - point.x) * (b.y - a.y)).abs();
    return area / math.sqrt(lengthSquared);
  }

  /// Catmull-Rom handles, converted to the cubic Béziers the renderer draws.
  ///
  /// The tangent at a vertex is the line between its neighbours, and a sixth
  /// of that on each side is the standard conversion from a Catmull-Rom spline
  /// to Bézier control points. The ends of an open path get no handles, which
  /// the parser reads as "no curvature here" and the painter draws straight —
  /// the alternative is inventing a curve past the last fix that was never
  /// driven.
  static List<TrackPathPoint> _withHandles(List<GeoPoint> points, bool closed) {
    final int count = points.length;

    return <TrackPathPoint>[
      for (int i = 0; i < count; i++)
        () {
          final GeoPoint at = points[i];
          final GeoPoint? before = i > 0
              ? points[i - 1]
              : (closed ? points[count - 1] : null);
          final GeoPoint? after = i < count - 1
              ? points[i + 1]
              : (closed ? points[0] : null);

          if (before == null || after == null) {
            return TrackPathPoint(point: at);
          }

          final double dLat = (after.latitude - before.latitude) / 6;
          final double dLng = (after.longitude - before.longitude) / 6;

          return TrackPathPoint(
            point: at,
            incoming: GeoPoint(
              latitude: at.latitude - dLat,
              longitude: at.longitude - dLng,
            ),
            outgoing: GeoPoint(
              latitude: at.latitude + dLat,
              longitude: at.longitude + dLng,
            ),
          );
        }(),
    ];
  }
}

/// Degrees flattened to metres about one origin.
///
/// Good to well under a metre across a circuit, which is far finer than the
/// tolerances this is used with. Anything more careful would be arithmetic
/// spent on precision the GPS does not have.
class _LocalPlane {
  const _LocalPlane({required this.origin, required this.metresPerLongitude});

  factory _LocalPlane.around(GeoPoint origin) => _LocalPlane(
    origin: origin,
    metresPerLongitude:
        _metresPerLatitude * math.cos(origin.latitude * math.pi / 180),
  );

  static const double _metresPerLatitude = 111320;

  final GeoPoint origin;
  final double metresPerLongitude;

  _Point project(GeoPoint point) => _Point(
    (point.longitude - origin.longitude) * metresPerLongitude,
    (point.latitude - origin.latitude) * _metresPerLatitude,
  );
}

class _Point {
  const _Point(this.x, this.y);

  final double x;
  final double y;
}
