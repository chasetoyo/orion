import 'dart:math' as math;
import 'dart:ui';

import 'geo_bounds.dart';
import 'geo_point.dart';

/// Spherical Web Mercator — the projection every raster tile scheme uses.
///
/// Deliberately separate from `TrackProjection`, which normalises a point set
/// into its own box and is free to pick whatever transform draws a legible
/// 44-pixel icon. This one has no such freedom: it has to agree, pixel for
/// pixel, with the tiles a map server hands back, so it is the standard
/// formula and nothing else.
///
/// Coordinates are "world pixels": the whole earth is a square of
/// `tileSize * 2^zoom` pixels, with the origin at the north-west corner.
abstract final class WebMercator {
  /// Edge length of one tile at its own zoom level.
  static const double tileSize = 256;

  /// Mercator sends the poles to infinity, so every tile scheme cuts the world
  /// here to keep it square. Latitudes past this clamp rather than blow up.
  static const double maxLatitude = 85.05112878;

  static double worldSize(double zoom) =>
      tileSize * math.pow(2, zoom).toDouble();

  static Offset project(GeoPoint point, double zoom) {
    final double scale = worldSize(zoom);
    final double latitude = point.latitude.clamp(-maxLatitude, maxLatitude);
    final double sin = math.sin(latitude * math.pi / 180);

    return Offset(
      (point.longitude + 180) / 360 * scale,
      (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * scale,
    );
  }

  static GeoPoint unproject(Offset pixel, double zoom) {
    final double scale = worldSize(zoom);
    final double n = math.pi * (1 - 2 * pixel.dy / scale);

    return GeoPoint(
      // atan(sinh(n)), written out because dart:math has no sinh.
      latitude: math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi,
      longitude: pixel.dx / scale * 360 - 180,
    );
  }

  /// The largest zoom at which [bounds] still fits inside [size], leaving
  /// [padding] free on every edge.
  ///
  /// Fractional: the camera scales tiles between integer levels, so rounding
  /// here would either crop the circuit or leave it swimming in the frame.
  static double zoomToFit(GeoBounds bounds, Size size, {double padding = 0}) {
    final double width = size.width - padding * 2;
    final double height = size.height - padding * 2;
    if (width <= 0 || height <= 0) return 0;

    // Measured at zoom 0, where the world is one tile, so the ratio below is
    // itself the scale factor and log2 of it is the zoom.
    final Offset northWest = project(
      GeoPoint(latitude: bounds.north, longitude: bounds.west),
      0,
    );
    final Offset southEast = project(
      GeoPoint(latitude: bounds.south, longitude: bounds.east),
      0,
    );

    final double spanX = (southEast.dx - northWest.dx).abs();
    final double spanY = (southEast.dy - northWest.dy).abs();
    // A box with no area — one point, or a stored geometry that collapsed.
    // There is no fit to compute, so hand back a close-in street view.
    if (spanX <= 0 && spanY <= 0) return 16;

    final double fit = math.min(
      spanX <= 0 ? double.infinity : width / spanX,
      spanY <= 0 ? double.infinity : height / spanY,
    );

    return math.log(fit) / math.ln2;
  }
}
