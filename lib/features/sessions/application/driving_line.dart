import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/outline_trace.dart';
import 'lap_trace.dart';

/// The stretch of track that belongs to one turn, in metres from the start
/// line. Halfway to the turns either side, so the turns share out the lap.
typedef TurnStretch = ({int number, double startM, double apexM, double endM});

/// A layout's driving line, from the start line and in the direction a lap
/// runs. It is what two laps are matched on: the same metre is the same place
/// on every lap, however wide either was driven.
///
/// Laid out the way Perseus does it (`LapLine` and `DeriveCornerPlan`), so a
/// turn's number here is its `corner_index` there, plus one.
class DrivingLine {
  DrivingLine._(this.points, this.lengthM, {required this.closed}) {
    final GeoPoint origin = points.first;
    _origin = origin;
    _lngScale = _metresPerDegree * math.cos(origin.latitude * math.pi / 180);
    _x = Float64List.fromList(<double>[
      for (final GeoPoint p in points) _xOf(p),
    ]);
    _y = Float64List.fromList(<double>[
      for (final GeoPoint p in points) _yOf(p),
    ]);
    _stepM = lengthM / _spans;
  }

  /// Null when the layout has no driving line, which is about half of them.
  static DrivingLine? of(StoredTrackConfig config) {
    final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
    if (path == null) return null;
    OutlineTrace line = OutlineTrace.fromPath(path);
    if (!line.isUsable) return null;

    final List<GeoPoint> corners = TrackGeometry.parsePoints(config.corners);
    if (line.closed && _runsAgainst(line, corners)) line = line.reversed();

    final GeoSegment? start = TrackGeometry.parseSegment(config.startLine);
    final double from = line.closed && start != null
        ? line.nearest(start.midpoint).at
        : 0;
    final double length = line.length;
    final int spans = math.max(
      8,
      (length / (length / 800).clamp(1, 5)).round(),
    );
    final DrivingLine laid = DrivingLine._(
      <GeoPoint>[
        for (int i = 0; i < (line.closed ? spans : spans + 1); i++)
          line.pointAt(from + length * i / spans),
      ],
      length,
      closed: line.closed,
    );
    laid.turns = _turnsOf(laid, corners);
    return laid;
  }

  static const double _metresPerDegree = 6371008.8 * math.pi / 180;

  /// Farther off than this and the car was not on the track.
  static const double _offLineM = 50;

  /// Evenly spaced. A closed line's last point is one step short of its first.
  final List<GeoPoint> points;
  final double lengthM;
  final bool closed;

  /// Every turn in lap order. Empty on a layout with no corners.
  late final List<TurnStretch> turns;

  late final GeoPoint _origin;
  late final double _lngScale;
  late final Float64List _x;
  late final Float64List _y;
  late final double _stepM;

  int get _spans => closed ? points.length : points.length - 1;

  double _xOf(GeoPoint p) => (p.longitude - _origin.longitude) * _lngScale;
  double _yOf(GeoPoint p) => (p.latitude - _origin.latitude) * _metresPerDegree;

  /// Corners are stored in lap order, so visiting them in turn goes round the
  /// line about once along the lap, and many times against it.
  static bool _runsAgainst(OutlineTrace line, List<GeoPoint> corners) {
    if (corners.length < 3) return false;
    final List<double> at = <double>[
      for (final GeoPoint c in corners) line.nearest(c).at,
    ];
    double travelled = 0;
    for (int i = 0; i < at.length; i++) {
      travelled += line.forward(at[i], at[(i + 1) % at.length]);
    }
    return 2 * (travelled / line.length).round() > corners.length;
  }

  static List<TurnStretch> _turnsOf(DrivingLine line, List<GeoPoint> corners) {
    final List<double> apexes = <double>[
      for (final GeoPoint c in corners)
        if (line._nearest(c, 0, line._spans) case final double at) at,
    ]..sort();
    return <TurnStretch>[
      for (int i = 0; i < apexes.length; i++)
        (
          number: i + 1,
          startM: i == 0 ? 0 : (apexes[i - 1] + apexes[i]) / 2,
          apexM: apexes[i],
          endM: i == apexes.length - 1
              ? line.lengthM
              : (apexes[i] + apexes[i + 1]) / 2,
        ),
    ];
  }

  /// Metres along the line of the place nearest [p], looking only at spans
  /// [from] up to [to]. On a closed line those carry on past either end.
  /// Null when [p] is not on the track.
  double? _nearest(GeoPoint p, int from, int to) {
    final double px = _xOf(p);
    final double py = _yOf(p);
    final int count = points.length;
    double best = _offLineM * _offLineM;
    double? at;
    for (int k = from; k < to; k++) {
      if (!closed && (k < 0 || k >= _spans)) continue;
      final int a = k % count;
      final int b = (a + 1) % count;
      final double dx = _x[b] - _x[a];
      final double dy = _y[b] - _y[a];
      final double square = dx * dx + dy * dy;
      final double t = square == 0
          ? 0
          : (((px - _x[a]) * dx + (py - _y[a]) * dy) / square).clamp(0.0, 1.0);
      final double ox = px - _x[a] - dx * t;
      final double oy = py - _y[a] - dy * t;
      final double off = ox * ox + oy * oy;
      if (off < best) {
        best = off;
        at = (k + t) * _stepM;
      }
    }
    return at;
  }

  /// The line from [fromM] to [toM], for drawing one part of the track.
  List<GeoPoint> slice(double fromM, double toM) {
    GeoPoint at(double m) {
      final double k = m / _stepM;
      final int i = closed ? k.floor() : k.floor().clamp(0, _spans - 1);
      return GeoPoint.lerp(
        points[i % points.length],
        points[(i + 1) % points.length],
        k - i,
      );
    }

    return <GeoPoint>[
      at(fromM),
      for (int k = (fromM / _stepM).floor() + 1; k * _stepM < toM; k++)
        points[k % points.length],
      at(toM),
    ];
  }

  /// One lap's [samples] placed on the line. Null when it was hardly on it.
  LapTrace? trace(List<StoredSample> samples) {
    final List<TracePoint> placed = <TracePoint>[];
    final double backM = math.min(30, lengthM / 20);
    final double aheadM = math.min(150, lengthM / 8);
    StoredSample? last;
    double at = 0;
    bool lost = false;
    for (final StoredSample s in samples) {
      double travelled = 0;
      if (last != null) {
        // A receiver that lost its fix repeats the last one as the car moves.
        if (s.speedMph >= _stoppedMph &&
            s.lat == last.lat &&
            s.lng == last.lng) {
          continue;
        }
        final double seconds = s.elapsedS - last.elapsedS;
        travelled =
            Speed.fromMph(math.max(s.speedMph, last.speedMph)).metresPerSecond *
            seconds;
        lost =
            lost ||
            seconds > _longestGapS ||
            haversineBetween(last.position, s.position).metres >
                _offLineM + _fastestCarMps * seconds;
      }
      last = s;
      // Near where the car just was: on a track that doubles back, the
      // nearest point of all can belong to another part of the lap.
      final int from = ((at - backM) / _stepM).floor();
      final int to = ((at + aheadM + travelled) / _stepM).ceil();
      final double? found =
          _nearest(s.position, from, math.min(to, from + _spans)) ??
          _nearest(s.position, 0, _spans);
      if (found == null) continue;
      // GPS scatter at low speed can step backwards. The first pass counts.
      if (placed.isNotEmpty && found <= placed.last.metres) continue;
      at = found;
      placed.add((
        metres: found,
        seconds: s.elapsedS,
        mph: s.speedMph,
        lost: lost,
      ));
      lost = false;
    }
    return LapTrace.from(placed, lengthM: lengthM);
  }

  /// The same limits Perseus gives up on a lost position at.
  static const double _stoppedMph = 5;
  static const double _longestGapS = 2.5;
  static const double _fastestCarMps = 100;
}
