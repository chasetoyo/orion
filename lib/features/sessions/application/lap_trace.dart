import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/units/measurements.dart';
import 'lap_analysis.dart';

/// Where a car was along the driving line, and when. [lost] when its position
/// went unseen on the way there from the point before.
typedef TracePoint = ({double metres, double seconds, double mph, bool lost});

/// One lap laid along the driving line: when the car reached each metre, and
/// how fast it was going.
///
/// Two laps are compared by asking both for the same metre. Comparing them at
/// the same share of the distance each was driven puts a lap that ran wide
/// early a few metres out for the rest of the way round.
class LapTrace {
  LapTrace._(this.metres, this.ms, this.mph, this._lost, this.fixIntervalS);

  /// [points] must run forwards. Null when they cover too little to use.
  static LapTrace? from(List<TracePoint> points, {required double lengthM}) {
    if (points.length < _fewestPoints) return null;

    /// The moment the car was at [atM], a little beyond the end point [p].
    TracePoint? beyond(TracePoint p, double atM) {
      final double speed = Speed.fromMph(p.mph).metresPerSecond;
      final double off = atM - p.metres;
      if (speed <= 0 || off.abs() / speed > _farthestEndS) return null;
      return (
        metres: atM,
        seconds: p.seconds + off / speed,
        mph: p.mph,
        lost: false,
      );
    }

    // A lap's first and last fixes fall short of the line by up to one step.
    final List<TracePoint> all = <TracePoint>[
      if (points.first.metres > 0) ?beyond(points.first, 0),
      ...points,
      if (points.last.metres < lengthM) ?beyond(points.last, lengthM),
    ];
    final List<double> steps = <double>[
      for (int i = 1; i < points.length; i++)
        points[i].seconds - points[i - 1].seconds,
    ]..sort();
    final Float64List metres = Float64List.fromList(<double>[
      for (final TracePoint p in all) p.metres,
    ]);
    final LapTrace onSessionClock = LapTrace._(
      metres,
      Float64List.fromList(<double>[
        for (final TracePoint p in all) p.seconds * 1000,
      ]),
      Float64List.fromList(<double>[for (final TracePoint p in all) p.mph]),
      <bool>[for (final TracePoint p in all) p.lost],
      steps[steps.length ~/ 2],
    );
    final double startMs = onSessionClock.msAt(0) ?? onSessionClock.ms.first;
    for (int i = 0; i < onSessionClock.ms.length; i++) {
      onSessionClock.ms[i] -= startMs;
    }
    return onSessionClock;
  }

  static const int _fewestPoints = 10;
  static const double _farthestEndS = 2.5;

  /// Metres along the driving line, rising.
  final Float64List metres;

  /// Milliseconds since the start line, one per entry of [metres].
  final Float64List ms;

  /// Speed, one per entry of [metres].
  final Float64List mph;

  final List<bool> _lost;

  /// The usual time between two fixes.
  final double fixIntervalS;

  /// When the car reached [atM], in milliseconds since the start line. Null
  /// when the lap was not seen there.
  double? msAt(double atM) {
    final (int, double)? at = _between(atM);
    if (at == null) return null;
    final (int i, double t) = at;
    return ms[i] + (ms[i + 1] - ms[i]) * t;
  }

  /// How fast the car was going at [atM].
  double? mphAt(double atM) {
    final (int, double)? at = _between(atM);
    if (at == null) return null;
    final (int i, double t) = at;
    return mph[i] + (mph[i + 1] - mph[i]) * t;
  }

  /// Where the car was [atMs] into the lap.
  double metresAt(double atMs) {
    final (int i, double t) = LapAnalysis.bracketFor(ms, atMs);
    return metres[i] + (metres[i + 1] - metres[i]) * t;
  }

  /// How long the car took from one place to another. Null when it was not
  /// seen at both.
  double? msBetween(double fromM, double toM) {
    final double? from = msAt(fromM);
    final double? to = msAt(toM);
    return from == null || to == null ? null : to - from;
  }

  /// The fix before [atM], and the share of the time to the next one at which
  /// the car got there.
  ///
  /// The car changes speed evenly between fixes. Taking it to hold one speed
  /// is hundredths out under braking when fixes are a second apart.
  (int, double)? _between(double atM) {
    if (atM < metres.first || atM > metres.last) return null;
    final (int i, double share) = LapAnalysis.bracketFor(metres, atM);
    if (_lost[i + 1]) return null;
    final double from = mph[i];
    final double to = mph[i + 1];
    if (from + to <= 0) return (i, share);
    final double root = math.sqrt(
      from * from + (to - from) * (from + to) * share,
    );
    return (i, from + root <= 0 ? share : share * (from + to) / (from + root));
  }
}
