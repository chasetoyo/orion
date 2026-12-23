import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'measurements.dart';

/// A position on the earth, in degrees.
///
/// Lives in `core` rather than in the location service because both the
/// location layer and the track geometry produce them, and neither should
/// depend on the other.
@immutable
class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  /// The point [t] of the way from [a] to [b], straight in degrees. For
  /// neighbouring GPS samples, where the earth's curve is nothing.
  static GeoPoint lerp(GeoPoint a, GeoPoint b, double t) => GeoPoint(
    latitude: a.latitude + (b.latitude - a.latitude) * t,
    longitude: a.longitude + (b.longitude - a.longitude) * t,
  );

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeoPoint &&
          // Roughly a centimetre. Exact float equality on coordinates that have
          // been through JSON and a projection would be meaningless.
          (other.latitude - latitude).abs() < 1e-9 &&
          (other.longitude - longitude).abs() < 1e-9;

  @override
  int get hashCode =>
      Object.hash((latitude * 1e9).round(), (longitude * 1e9).round());

  @override
  String toString() =>
      'GeoPoint(${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)})';
}

/// Great-circle distance between two points.
///
/// Haversine on a spherical earth. The error against a proper ellipsoidal
/// calculation is about 0.3%, which at "132 miles away" is a third of a mile —
/// far below what the number is used for.
Distance haversineBetween(GeoPoint a, GeoPoint b) {
  const double earthRadiusMetres = 6371008.8;

  final double lat1 = _radians(a.latitude);
  final double lat2 = _radians(b.latitude);
  final double deltaLat = _radians(b.latitude - a.latitude);
  final double deltaLng = _radians(b.longitude - a.longitude);

  final double h =
      math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.sin(deltaLng / 2) *
          math.sin(deltaLng / 2);

  // Clamped because floating-point drift can push h a hair above 1, and asin
  // of that is NaN.
  final double c = 2 * math.asin(math.min(1, math.sqrt(h)));
  return Distance.fromMetres(earthRadiusMetres * c);
}

double _radians(double degrees) => degrees * math.pi / 180;
