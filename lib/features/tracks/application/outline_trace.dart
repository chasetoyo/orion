import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/track_geometry.dart';

/// A track's outline as a line a driver can tap on, measured in metres.
///
/// Every timing line the editor places is a position *along* this — a start
/// line is "1.2 km in", a split "300 m after that" — and the line itself is
/// stood across the outline at that point. That is what lets a tap snap: the
/// driver says roughly where, and the outline says exactly where and which
/// way across the track is.
///
/// Points run in the direction a lap is driven. [reversed] is how a driver
/// says it runs the other way, and the order is what the saved driving line
/// carries — `TrackOutline.startLineTravel` reads the start line's arrow from
/// it.
///
/// Measured on a local plane rather than on the sphere: a circuit is a couple
/// of kilometres across, where the difference is millimetres, and a plane
/// makes nearest-point and tangent a few lines each.
@immutable
class OutlineTrace {
  OutlineTrace(List<GeoPoint> points, {required this.closed})
    : points = List<GeoPoint>.unmodifiable(points) {
    _origin = points.isEmpty
        ? const GeoPoint(latitude: 0, longitude: 0)
        : points.first;
    _cosLat = math.cos(_origin.latitude * math.pi / 180);
    _xy = <Offset>[for (final GeoPoint p in points) _toPlane(p)];
    _cumulative = <double>[0];
    for (int i = 1; i < _xy.length; i++) {
      _cumulative.add(_cumulative.last + (_xy[i] - _xy[i - 1]).distance);
    }
    _closingLength = closed && _xy.length > 2
        ? (_xy.first - _xy.last).distance
        : 0;
  }

  /// A smooth line through a driver's taps.
  ///
  /// Catmull-Rom through every tap, sampled densely enough that snapping a
  /// line to it lands on the curve rather than on a chord — "the line smooths
  /// itself between points", as the step promises.
  factory OutlineTrace.smoothed(List<GeoPoint> taps, {required bool closed}) {
    if (taps.length < 3) return OutlineTrace(taps, closed: closed);
    const int steps = 10;
    final int n = taps.length;
    final List<GeoPoint> out = <GeoPoint>[];
    final int segments = closed ? n : n - 1;
    for (int i = 0; i < segments; i++) {
      final GeoPoint p0 = taps[closed ? (i - 1 + n) % n : math.max(i - 1, 0)];
      final GeoPoint p1 = taps[i];
      final GeoPoint p2 = taps[(i + 1) % n];
      final GeoPoint p3 = taps[closed ? (i + 2) % n : math.min(i + 2, n - 1)];
      for (int s = 0; s < steps; s++) {
        out.add(_catmullRom(p0, p1, p2, p3, s / steps));
      }
    }
    if (!closed) out.add(taps.last);
    return OutlineTrace(out, closed: closed);
  }

  /// The polyline a stored driving line describes, its Bézier segments
  /// sampled so a tap can snap to the curve.
  factory OutlineTrace.fromPath(TrackPath path) {
    const int steps = 8;
    final List<TrackPathPoint> p = path.points;
    final List<GeoPoint> out = <GeoPoint>[];
    final int segments = path.closed ? p.length : p.length - 1;
    for (int i = 0; i < segments; i++) {
      final TrackPathPoint from = p[i];
      final TrackPathPoint to = p[(i + 1) % p.length];
      final GeoPoint c1 = from.outgoing ?? from.point;
      final GeoPoint c2 = to.incoming ?? to.point;
      for (int s = 0; s < steps; s++) {
        out.add(_bezier(from.point, c1, c2, to.point, s / steps));
      }
    }
    if (!path.closed && p.isNotEmpty) out.add(p.last.point);
    return OutlineTrace(out, closed: path.closed);
  }

  final List<GeoPoint> points;

  /// A circuit: the last point joins back to the first.
  final bool closed;

  late final GeoPoint _origin;
  late final double _cosLat;
  late final List<Offset> _xy;
  late final List<double> _cumulative;
  late final double _closingLength;

  static const double _metresPerDegree = 111320;

  /// Half the width of a placed line. Wide enough that a GPS fix a few metres
  /// off the racing line still crosses it, narrow enough not to reach the
  /// next stretch of tarmac on a tight kart track.
  static const double lineHalfWidthMetres = 12;

  bool get isUsable => points.length >= 2 && length > 1;

  /// Metres, round the whole loop for a circuit.
  double get length =>
      (_cumulative.isEmpty ? 0 : _cumulative.last) + _closingLength;

  GeoBounds? get bounds => GeoBounds.fromPoints(points);

  /// Which way a circuit runs, read from its signed area. Meaningless for a
  /// point-to-point road, which has no inside.
  bool get isClockwise {
    double area = 0;
    for (int i = 0; i < _xy.length; i++) {
      final Offset a = _xy[i];
      final Offset b = _xy[(i + 1) % _xy.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    // x east, y north: a positive area runs anticlockwise.
    return area < 0;
  }

  OutlineTrace reversed() =>
      OutlineTrace(points.reversed.toList(), closed: closed);

  /// [at] brought into `0..length` — round the loop on a circuit, clamped to
  /// the road's ends otherwise.
  double wrap(double at) {
    final double total = length;
    if (total <= 0) return 0;
    if (!closed) return at.clamp(0, total);
    final double m = at % total;
    return m < 0 ? m + total : m;
  }

  /// How far a driver travels from [from] to reach [to]. On a circuit that
  /// goes round the corner of the loop rather than backwards.
  double forward(double from, double to) {
    if (!closed) return to - from;
    return wrap(to - from);
  }

  /// The nearest point of the outline to [point]: how far along it is, and
  /// how many metres off the line [point] lies.
  ///
  /// With [around], only what is [within] that many metres of it along the
  /// outline is considered.
  ({double at, double metres}) nearest(
    GeoPoint point, {
    double? around,
    double within = double.infinity,
  }) {
    final Offset p = _toPlane(point);
    double bestAt = 0;
    double best = double.infinity;
    final int segments = closed ? _xy.length : _xy.length - 1;
    for (int i = 0; i < segments; i++) {
      final Offset a = _xy[i];
      final Offset b = _xy[(i + 1) % _xy.length];
      final Offset ab = b - a;
      if (around != null &&
          !_isNear(_startOf(i), ab.distance, around, within)) {
        continue;
      }
      final double len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      final double t = len2 == 0
          ? 0
          : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0, 1);
      final Offset q = a + ab * t;
      final double d = (p - q).distance;
      if (d < best) {
        best = d;
        bestAt = _startOf(i) + math.sqrt(len2) * t;
      }
    }
    return (at: bestAt, metres: best);
  }

  GeoPoint pointAt(double at) => _toGeo(_planeAt(wrap(at)).$1);

  /// A timing line stood across the outline at [at], square to the direction
  /// of travel.
  ///
  /// Posts run left to right as the driver sees the track. The detector does
  /// not care — it takes the direction of the first crossing as the lap's —
  /// but a consistent order costs nothing.
  GeoSegment lineAcross(double at) {
    final (Offset centre, Offset unit) = _planeAt(wrap(at));
    final Offset left = Offset(-unit.dy, unit.dx) * lineHalfWidthMetres;
    return GeoSegment(a: _toGeo(centre + left), b: _toGeo(centre - left));
  }

  /// The outline from [from] to [to] in the direction of travel, for painting
  /// one sector in its own colour.
  List<GeoPoint> slice(double from, double to) {
    // A whole lap from the start line round to itself: [forward] would call
    // that no distance at all.
    final double span = closed && to - from >= length - 1e-6
        ? length
        : forward(wrap(from), wrap(to));
    if (span <= 0) return const <GeoPoint>[];
    const double step = 5;
    final int count = math.max(2, (span / step).ceil() + 1);
    return <GeoPoint>[
      for (int i = 0; i < count; i++) pointAt(from + span * i / (count - 1)),
    ];
  }

  /// Whether any of the segment starting at [start] is [within] of [around].
  bool _isNear(double start, double span, double around, double within) {
    final double past = forward(start, around);
    if (past >= 0 && past <= span + within) return true;
    return closed ? length - past <= within : -past <= within;
  }

  double _startOf(int segment) => _cumulative[segment];

  (Offset, Offset) _planeAt(double at) {
    final int segments = closed ? _xy.length : _xy.length - 1;
    for (int i = 0; i < segments; i++) {
      final Offset a = _xy[i];
      final Offset b = _xy[(i + 1) % _xy.length];
      final double len = (b - a).distance;
      final double start = _startOf(i);
      if (at <= start + len || i == segments - 1) {
        final double t = len == 0 ? 0 : ((at - start) / len).clamp(0, 1);
        final Offset unit = len == 0 ? const Offset(1, 0) : (b - a) / len;
        return (a + (b - a) * t, unit);
      }
    }
    return (_xy.isEmpty ? Offset.zero : _xy.first, const Offset(1, 0));
  }

  Offset _toPlane(GeoPoint p) => Offset(
    (p.longitude - _origin.longitude) * _metresPerDegree * _cosLat,
    (p.latitude - _origin.latitude) * _metresPerDegree,
  );

  GeoPoint _toGeo(Offset xy) => GeoPoint(
    latitude: _origin.latitude + xy.dy / _metresPerDegree,
    longitude: _origin.longitude + xy.dx / (_metresPerDegree * _cosLat),
  );

  static GeoPoint _catmullRom(
    GeoPoint p0,
    GeoPoint p1,
    GeoPoint p2,
    GeoPoint p3,
    double t,
  ) {
    double c(double a, double b, double c, double d) {
      final double t2 = t * t;
      final double t3 = t2 * t;
      return 0.5 *
          (2 * b +
              (-a + c) * t +
              (2 * a - 5 * b + 4 * c - d) * t2 +
              (-a + 3 * b - 3 * c + d) * t3);
    }

    return GeoPoint(
      latitude: c(p0.latitude, p1.latitude, p2.latitude, p3.latitude),
      longitude: c(p0.longitude, p1.longitude, p2.longitude, p3.longitude),
    );
  }

  static GeoPoint _bezier(
    GeoPoint p0,
    GeoPoint c1,
    GeoPoint c2,
    GeoPoint p1,
    double t,
  ) {
    final double u = 1 - t;
    double b(double a, double b, double c, double d) =>
        u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
    return GeoPoint(
      latitude: b(p0.latitude, c1.latitude, c2.latitude, p1.latitude),
      longitude: b(p0.longitude, c1.longitude, c2.longitude, p1.longitude),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutlineTrace &&
          other.closed == closed &&
          listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(closed, Object.hashAll(points));
}
