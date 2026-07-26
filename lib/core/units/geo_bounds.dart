import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'geo_point.dart';
import 'measurements.dart';

/// An axis-aligned latitude/longitude box.
///
/// Deliberately geographic rather than projected: [TrackProjection] also walks
/// a point list computing a bounding box, but it throws the extents away and
/// what it returns is normalised screen space. Answering "is the car still at
/// the circuit" needs the degrees back.
///
/// Axis-aligned in degrees is a loose fit for a circuit that runs diagonally,
/// which is exactly right for the one question it's asked — it errs towards
/// "still at the track", and ending a session early is far worse than ending
/// it late.
@immutable
class GeoBounds {
  const GeoBounds({
    required this.south,
    required this.north,
    required this.west,
    required this.east,
  });

  /// Null for fewer than one point, or when every coordinate is identical and
  /// the box would have no area — callers fall back rather than test against a
  /// degenerate box.
  static GeoBounds? fromPoints(List<GeoPoint> points) {
    if (points.isEmpty) return null;

    double south = points.first.latitude;
    double north = points.first.latitude;
    double west = points.first.longitude;
    double east = points.first.longitude;

    for (final GeoPoint p in points.skip(1)) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }

    if (south == north && west == east) return null;
    return GeoBounds(south: south, north: north, west: west, east: east);
  }

  /// A square box centred on [centre], [radius] in every direction. The
  /// fallback when a configuration carries no drawable geometry at all.
  static GeoBounds around(GeoPoint centre, Distance radius) {
    final double latDelta = radius.metres / _metresPerDegreeLatitude;
    // A degree of longitude shrinks with the cosine of latitude; without this
    // the box is a third too narrow at 46° north.
    final double lngDelta =
        radius.metres /
        (_metresPerDegreeLatitude * _cosLatitude(centre.latitude));

    return GeoBounds(
      south: centre.latitude - latDelta,
      north: centre.latitude + latDelta,
      west: centre.longitude - lngDelta,
      east: centre.longitude + lngDelta,
    );
  }

  final double south;
  final double north;
  final double west;
  final double east;

  GeoPoint get centre => GeoPoint(
    latitude: (south + north) / 2,
    longitude: (west + east) / 2,
  );

  bool contains(GeoPoint point) =>
      point.latitude >= south &&
      point.latitude <= north &&
      point.longitude >= west &&
      point.longitude <= east;

  /// Grows the box by [margin] on all four sides.
  ///
  /// A circuit's recorded geometry is its racing line, not its property
  /// boundary — pit lane, paddock and run-off all sit outside it, and a driver
  /// in the pits has not left the track.
  GeoBounds padded(Distance margin) {
    final double latDelta = margin.metres / _metresPerDegreeLatitude;
    final double lngDelta =
        margin.metres /
        (_metresPerDegreeLatitude * _cosLatitude(centre.latitude));

    return GeoBounds(
      south: south - latDelta,
      north: north + latDelta,
      west: west - lngDelta,
      east: east + lngDelta,
    );
  }

  /// Mean metres per degree of latitude on a spherical earth — the same
  /// sphere [haversineBetween] uses, so the two agree.
  static const double _metresPerDegreeLatitude = 111319.49;

  static double _cosLatitude(double latitude) {
    final double value = math.cos(latitude * math.pi / 180).abs();
    // No circuit sits at a pole, but a zero here would divide by zero.
    return value < 1e-6 ? 1e-6 : value;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeoBounds &&
          (other.south - south).abs() < 1e-9 &&
          (other.north - north).abs() < 1e-9 &&
          (other.west - west).abs() < 1e-9 &&
          (other.east - east).abs() < 1e-9;

  @override
  int get hashCode => Object.hash(
    (south * 1e9).round(),
    (north * 1e9).round(),
    (west * 1e9).round(),
    (east * 1e9).round(),
  );

  @override
  String toString() =>
      'GeoBounds(S${south.toStringAsFixed(5)} N${north.toStringAsFixed(5)} '
      'W${west.toStringAsFixed(5)} E${east.toStringAsFixed(5)})';
}
