import 'dart:math' as math;

import 'package:orion/core/units/geo_point.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';

/// A made-up circuit with six turns, and laps of it whose time through every
/// part is known exactly, to check what is worked out from their GPS.
class Circuit {
  Circuit() {
    double m = 0;
    for (int i = 0; i <= _steps; i++) {
      _metres.add(m);
      final (double, double) a = _at(i / _steps);
      final (double, double) b = _at((i + 1) / _steps);
      m += math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2));
    }
  }

  static const int _steps = 3600;
  static const double _lat = 39.7;
  static const double _lng = -104;
  final List<double> _metres = <double>[];

  double get lengthM => _metres.last;

  /// East and north of the middle, in metres, [share] of the way round.
  static (double, double) _at(double share, [double wideM = 0]) {
    final double a = share * 2 * math.pi;
    final double r = 320 * (1 + 0.28 * math.cos(3 * a + 1)) + wideM;
    return (1.5 * r * math.cos(a), r * math.sin(a));
  }

  static GeoPoint _geo((double, double) p) => GeoPoint(
    latitude: _lat + p.$2 / 111195,
    longitude: _lng + p.$1 / (111195 * math.cos(_lat * math.pi / 180)),
  );

  /// Where turn [number] is slowest, as a share of the angle round.
  static double apexShare(int number) => (number - 0.5) / 6;

  double _shareAt(double metres) {
    int low = 0;
    int high = _steps;
    while (high - low > 1) {
      final int middle = (low + high) ~/ 2;
      _metres[middle] <= metres ? low = middle : high = middle;
    }
    final double span = _metres[high] - _metres[low];
    return (low + (metres - _metres[low]) / span) / _steps;
  }

  double metresOf(double share) => _metres[(share * _steps).round()];

  /// The layout as the catalogue holds it. [backwards] stores its points
  /// against the way a lap runs, as some seeded ones are.
  StoredTrackConfig config({
    String id = 'circuit',
    bool backwards = false,
    bool withCorners = true,
  }) {
    final List<GeoPoint> points = <GeoPoint>[
      // Begins part way round: a line can start anywhere on the circuit.
      for (int i = 0; i < 240; i++) _geo(_at((i + 70) / 240)),
    ];
    String pair(GeoPoint p) => '[${p.latitude},${p.longitude}]';
    final GeoPoint inside = _geo(_at(0, -15));
    final GeoPoint outside = _geo(_at(0, 15));
    return StoredTrackConfig(
      id: id,
      trackId: 'track',
      name: 'Full',
      isDefault: true,
      official: true,
      startLine:
          '[${inside.latitude},${inside.longitude},'
          '${outside.latitude},${outside.longitude}]',
      corners: withCorners
          ? '[${<String>[for (int n = 1; n <= 6; n++) pair(_geo(_at(apexShare(n))))].join(',')}]'
          : null,
      sampleDrivingLine:
          '{"closed":true,"points":[${<String>[for (final GeoPoint p in backwards ? points.reversed : points) '{"lat":${p.latitude},"lng":${p.longitude}}'].join(',')}]}',
    );
  }

  /// How fast a lap goes at [metres], in metres a second, when it gives away
  /// `slow[turn]` of its speed around each turn.
  double _speed(double metres, Map<int, double> slow) {
    double speed = 48;
    for (int n = 1; n <= 6; n++) {
      double off = (metres - metresOf(apexShare(n))).abs();
      off = math.min(off, lengthM - off);
      final double near = math.exp(-off * off / (2 * 60 * 60));
      speed -= near * (20 + 28 * (slow[n] ?? 0));
    }
    return speed;
  }

  /// Seconds from the start line to [toM].
  double secondsTo(double toM, Map<int, double> slow) {
    double seconds = 0;
    const double step = 0.5;
    for (double m = 0; m < toM; m += step) {
      final double d = math.min(step, toM - m);
      seconds += d / _speed(m + d / 2, slow);
    }
    return seconds;
  }

  int durationMs(Map<int, double> slow) =>
      (secondsTo(lengthM, slow) * 1000).round();

  /// One lap's telemetry, a fix every [everyS], each up to about [noiseM] off.
  /// [wide] runs the lap that many metres off the line in its first half.
  List<StoredSample> lap(
    int number, {
    Map<int, double> slow = const <int, double>{},
    double startS = 0,
    double everyS = 0.1,
    double noiseM = 0,
    double wide = 0,
    String session = 'session',
  }) {
    final math.Random random = math.Random(number);
    final List<StoredSample> samples = <StoredSample>[];
    // The line is crossed part way between two fixes.
    double next = everyS * 0.4;
    double seconds = 0;
    double before = _speed(0, slow);
    const double step = 0.25;
    // GPS drifts rather than jumping about from one fix to the next.
    double east = 0;
    double north = 0;
    for (double m = 0; m < lengthM; m += step) {
      final double speed = _speed(m, slow);
      if (seconds >= next) {
        next += everyS;
        final double share = _shareAt(m);
        final double out = share < 0.5
            ? wide * math.sin(share * 12 * math.pi)
            : 0;
        final (double, double) at = _at(share, out);
        east = east * 0.95 + (random.nextDouble() - 0.5) * noiseM * 0.6;
        north = north * 0.95 + (random.nextDouble() - 0.5) * noiseM * 0.6;
        final GeoPoint p = _geo((at.$1 + east, at.$2 + north));
        samples.add(
          StoredSample(
            id: '$session/$number/${samples.length}',
            sessionId: session,
            lapNumber: number,
            elapsedS: startS + seconds,
            lat: p.latitude,
            lng: p.longitude,
            speedMph: speed * 2.236936,
            accelX: (speed - before) / everyS / 9.81,
          ),
        );
        before = speed;
      }
      seconds += step / speed;
    }
    return samples;
  }
}
