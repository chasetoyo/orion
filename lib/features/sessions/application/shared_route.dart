import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import 'drive_trace.dart';

/// A free drive's route as it may be shown to other people: without the ground
/// around where it began and ended, which is usually somebody's home.
@immutable
class SharedRoute {
  const SharedRoute({
    required this.positions,
    required this.elapsedS,
    required this.maxGapS,
  });

  final List<GeoPoint> positions;
  final List<double> elapsedS;

  /// A longer gap than this is a break in the line. Everything cut from the
  /// middle of a route leaves one, whatever its length.
  final double maxGapS;

  /// How far around each end is hidden.
  static const double hiddenM = 500;

  /// Null when nothing is left to draw once the ends are gone.
  ///
  /// Every pass near either end goes, not just the first and last stretch: a
  /// drive that circles back past its start would otherwise point at it.
  static SharedRoute? from(ApiSessionTrace trace) {
    final List<ApiTracePoint> points = trace.points;
    if (points.length < 2) return null;
    final GeoPoint start = points.first.position;
    final GeoPoint end = points.last.position;
    final double gap = dropoutGapS(<double>[
      for (final ApiTracePoint p in points) p.elapsedS,
    ]);

    final List<GeoPoint> positions = <GeoPoint>[];
    final List<double> elapsedS = <double>[];
    // Pushes everything after a cut later, so the cut always reads as a gap.
    double shift = 0;
    bool cut = false;
    for (final ApiTracePoint p in points) {
      if (_near(p.position, start) || _near(p.position, end)) {
        cut = positions.isNotEmpty;
        continue;
      }
      if (cut) shift += gap;
      cut = false;
      positions.add(p.position);
      elapsedS.add(p.elapsedS + shift);
    }
    if (positions.length < 2) return null;
    return SharedRoute(positions: positions, elapsedS: elapsedS, maxGapS: gap);
  }

  static bool _near(GeoPoint a, GeoPoint b) =>
      haversineBetween(a, b).metres < hiddenM;
}
