import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';

/// Where a session without laps has been, and how far that is.
///
/// Spaced out rather than kept fix by fix: a RaceBox sends twenty-five a
/// second, and an afternoon of those is more line than a map can redraw. The
/// recording keeps every one.
class DriveTrail {
  /// Close enough that a hairpin keeps its shape.
  static const double _spacingMetres = 8;

  /// Slower than this the car is parked, and what moves is the GPS.
  static const double _parkedMph = 2;

  /// A fix vaguer than this says little about which road the car is on.
  static const Distance _vaguest = Distance.fromMetres(50);

  final List<GeoPoint> _points = <GeoPoint>[];
  double _metres = 0;

  List<GeoPoint> get points => _points;

  Distance get distance => Distance.fromMetres(_metres);

  void add(PositionFix fix) {
    if (!fix.isAccurateWithin(_vaguest)) return;
    if (_points.isEmpty) {
      _points.add(fix.position);
      return;
    }
    if ((fix.speedMph ?? _parkedMph) < _parkedMph) return;
    final double step = haversineBetween(_points.last, fix.position).metres;
    if (step < _spacingMetres) return;
    _points.add(fix.position);
    _metres += step;
  }
}
