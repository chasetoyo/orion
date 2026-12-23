import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';

/// Parsers and encoders for the five geometry columns on a track configuration.
///
/// On the server these are `*json.RawMessage` — opaque blobs that Postgres
/// stores as `jsonb` and Go never inspects. The shape is therefore a **client
/// contract**, not a schema, and nothing validates it but us. Every parser
/// here returns null rather than throwing: one malformed blob must cost one
/// missing layout drawing, not the whole track list. The encoders are the
/// other half of that same contract and live here rather than beside the
/// request models that use them, so the two directions cannot drift apart.
///
/// The shapes, as they appear in Perseus' seed migration:
///
/// * `start_line` / `finish_line` — `[lat1, lng1, lat2, lng2]`
/// * `split_lines` — `[[lat1, lng1, lat2, lng2], ...]`
/// * `corners` — `[[lat, lng], ...]`
/// * `sample_driving_line` — `{"points": [{"lat", "lng", "prev": {...},
///   "next": {...}}], "closed": bool, "inDir": int}`
abstract final class TrackGeometry {
  /// A two-point segment from a flat four-number array.
  static GeoSegment? parseSegment(Object? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! List<Object?> || decoded.length < 4) return null;

    final double? lat1 = _asDouble(decoded[0]);
    final double? lng1 = _asDouble(decoded[1]);
    final double? lat2 = _asDouble(decoded[2]);
    final double? lng2 = _asDouble(decoded[3]);
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) {
      return null;
    }

    return GeoSegment(
      a: GeoPoint(latitude: lat1, longitude: lng1),
      b: GeoPoint(latitude: lat2, longitude: lng2),
    );
  }

  /// A list of segments. Entries that don't parse are dropped individually.
  static List<GeoSegment> parseSegments(Object? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! List<Object?>) return const <GeoSegment>[];

    return <GeoSegment>[
      for (final Object? entry in decoded)
        if (parseSegment(entry) case final GeoSegment segment) segment,
    ];
  }

  /// Corner apexes, as `[[lat, lng], ...]`.
  static List<GeoPoint> parsePoints(Object? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! List<Object?>) return const <GeoPoint>[];

    return <GeoPoint>[
      for (final Object? entry in decoded)
        if (entry is List<Object?> && entry.length >= 2)
          if (_asDouble(entry[0]) case final double lat)
            if (_asDouble(entry[1]) case final double lng)
              GeoPoint(latitude: lat, longitude: lng),
    ];
  }

  /// The sampled racing line, with its Bézier handles.
  ///
  /// Returns null when there is no usable line — which is the case for roughly
  /// half the seeded configurations, so callers must have a fallback.
  static TrackPath? parsePath(Object? raw) {
    final Object? decoded = _decode(raw);
    if (decoded is! Map<Object?, Object?>) return null;

    final Object? rawPoints = decoded['points'];
    if (rawPoints is! List<Object?>) return null;

    final List<TrackPathPoint> points = <TrackPathPoint>[
      for (final Object? entry in rawPoints)
        if (_parsePathPoint(entry) case final TrackPathPoint point) point,
    ];
    // Two points is the minimum that describes anything drawable.
    if (points.length < 2) return null;

    // Perseus leaves the key off the lines it derives from laps, which are
    // always loops, so only an explicit false is an open road.
    return TrackPath(points: points, closed: decoded['closed'] != false);
  }

  static TrackPathPoint? _parsePathPoint(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;

    final GeoPoint? point = _parseLatLng(raw);
    if (point == null) return null;

    // The handles are optional; a point without them is a corner in the
    // mathematical sense, and the painter falls back to a straight segment.
    return TrackPathPoint(
      point: point,
      incoming: _parseLatLng(raw['prev']),
      outgoing: _parseLatLng(raw['next']),
    );
  }

  static GeoPoint? _parseLatLng(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final double? lat = _asDouble(raw['lat']);
    final double? lng = _asDouble(raw['lng']);
    if (lat == null || lng == null) return null;
    return GeoPoint(latitude: lat, longitude: lng);
  }

  /// Geometry arrives as a decoded structure over HTTP but as a JSON string
  /// out of the local database, so both are accepted.
  static Object? _decode(Object? raw) {
    if (raw == null) return null;
    if (raw is! String) return raw;
    if (raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// A two-point segment back to `[lat1, lng1, lat2, lng2]`.
  static List<double> encodeSegment(GeoSegment segment) {
    return <double>[
      segment.a.latitude,
      segment.a.longitude,
      segment.b.latitude,
      segment.b.longitude,
    ];
  }

  /// A list of segments back to `[[lat1, lng1, lat2, lng2], ...]`.
  static List<List<double>> encodeSegments(List<GeoSegment> segments) {
    return <List<double>>[
      for (final GeoSegment segment in segments) encodeSegment(segment),
    ];
  }

  /// Corner apexes back to `[[lat, lng], ...]`.
  static List<List<double>> encodePoints(List<GeoPoint> points) {
    return <List<double>>[
      for (final GeoPoint point in points)
        <double>[point.latitude, point.longitude],
    ];
  }

  /// The sampled racing line back to `{"points": [...], "closed": bool}`.
  ///
  /// Deliberately omits `inDir`: [TrackPath] has nowhere to keep it, because
  /// nothing reads it on the way in either — `parsePath` never looks at that
  /// key. The client has no direction to report, and a fabricated `0` would
  /// be a guess dressed up as data, so the key is left off entirely rather
  /// than written wrong.
  static Map<String, Object?> encodePath(TrackPath path) {
    return <String, Object?>{
      'points': <Map<String, Object?>>[
        for (final TrackPathPoint point in path.points) _encodePathPoint(point),
      ],
      'closed': path.closed,
    };
  }

  static Map<String, Object?> _encodePathPoint(TrackPathPoint point) {
    return <String, Object?>{
      'lat': point.point.latitude,
      'lng': point.point.longitude,
      // A missing handle means "no curvature here" to the parser, so a point
      // without one must not gain an explicit null it never had.
      if (point.incoming != null) 'prev': _encodeLatLng(point.incoming!),
      if (point.outgoing != null) 'next': _encodeLatLng(point.outgoing!),
    };
  }

  static Map<String, double> _encodeLatLng(GeoPoint point) {
    return <String, double>{'lat': point.latitude, 'lng': point.longitude};
  }
}

/// A straight line across the track — start, finish, or a sector split.
@immutable
class GeoSegment {
  const GeoSegment({required this.a, required this.b});

  final GeoPoint a;
  final GeoPoint b;

  GeoPoint get midpoint => GeoPoint(
    latitude: (a.latitude + b.latitude) / 2,
    longitude: (a.longitude + b.longitude) / 2,
  );

  // Value equality, like [GeoPoint]. Without it every holder of a segment
  // compares by identity, so a rebuilt-but-identical draft looks changed and
  // anything keyed on it — a painter's `shouldRepaint`, a state class's `==` —
  // repaints or rebuilds for nothing.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeoSegment && other.a == a && other.b == b;

  @override
  int get hashCode => Object.hash(a, b);
}

/// One vertex of a racing line, with its cubic Bézier control handles.
@immutable
class TrackPathPoint {
  const TrackPathPoint({required this.point, this.incoming, this.outgoing});

  final GeoPoint point;

  /// Control handle on the approach side. Null means "no curvature here".
  final GeoPoint? incoming;

  /// Control handle on the exit side.
  final GeoPoint? outgoing;
}

/// A sampled racing line.
@immutable
class TrackPath {
  const TrackPath({required this.points, required this.closed});

  final List<TrackPathPoint> points;

  /// True for circuits, false for hill climbs and point-to-point stages.
  final bool closed;

  /// Every vertex, ignoring the handles — used for bounds and for the
  /// straight-line fallback.
  List<GeoPoint> get vertices => <GeoPoint>[
    for (final TrackPathPoint p in points) p.point,
  ];
}
