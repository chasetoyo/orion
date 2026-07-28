import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'geo_point.dart';

/// Projects geodetic coordinates into a centred, aspect-preserving 0..1 box.
///
/// Equirectangular with a `cos(latitude)` correction on longitude — without it
/// a circuit at 46° north comes out stretched by a third. Over a few kilometres
/// of tarmac this is indistinguishable from a real projection, and anything
/// more elaborate would be false precision for a 44-pixel icon.
///
/// Shared by the track layout painter and lap playback — both need the same
/// "a set of points, normalised into a drawable box" transform, just fed
/// different point sets.
@immutable
class TrackProjection {
  const TrackProjection._({
    required this.lngScale,
    required this.minX,
    required this.minY,
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  final double lngScale;
  final double minX;
  final double minY;

  /// Uniform divisor for both axes, which is what preserves the aspect ratio.
  final double scale;

  /// Centring shift for the axis that doesn't fill the box.
  final double offsetX;
  final double offsetY;

  static TrackProjection? forPoints(List<GeoPoint> points) {
    double meanLat = 0;
    for (final GeoPoint p in points) {
      meanLat += p.latitude;
    }
    meanLat /= points.length;
    final double lngScale = math.cos(meanLat * math.pi / 180).abs();
    // A track at the pole would collapse longitudinally; no such track exists,
    // but a zero here would divide by zero below.
    final double safeLngScale = lngScale < 1e-6 ? 1e-6 : lngScale;

    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;

    for (final GeoPoint p in points) {
      final double x = p.longitude * safeLngScale;
      // Latitude grows north; screen y grows down.
      final double y = -p.latitude;
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }

    final double spanX = maxX - minX;
    final double spanY = maxY - minY;
    final double scale = math.max(spanX, spanY);
    // Every point in the same place: nothing to draw.
    if (scale <= 0) return null;

    return TrackProjection._(
      lngScale: safeLngScale,
      minX: minX,
      minY: minY,
      scale: scale,
      offsetX: (1 - spanX / scale) / 2,
      offsetY: (1 - spanY / scale) / 2,
    );
  }

  /// Handles can sit slightly outside the vertex bounds, so results are not
  /// clamped to 0..1 — the painter's padding absorbs the overshoot.
  Offset project(GeoPoint point) {
    final double x = point.longitude * lngScale;
    final double y = -point.latitude;
    return Offset((x - minX) / scale + offsetX, (y - minY) / scale + offsetY);
  }
}
