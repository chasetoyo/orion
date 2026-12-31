import 'dart:math' as math;

import 'package:orion/core/units/geo_point.dart';

/// Where the car is, and what its instruments read, at one moment.
class CarState {
  const CarState({
    required this.position,
    required this.speedMps,
    required this.headingDegrees,
    required this.longitudinalG,
    required this.lateralG,
  });

  final GeoPoint position;
  final double speedMps;
  final double headingDegrees;
  final double longitudinalG;
  final double lateralG;
}

/// A made-up circuit of about 700 m with six turns, short enough to lap in
/// about half a minute.
///
/// Made up rather than taken from a recording: this repository is public and
/// most recorded drives have no licence. It also means every lap time is known
/// exactly before the drive starts.
class TestCircuit {
  TestCircuit({required this.centre}) {
    double metres = 0;
    double seconds = 0;
    for (int i = 0; i < _steps; i++) {
      _seconds.add(seconds);
      final double step = _distance(_at(i / _steps), _at((i + 1) / _steps));
      metres += step;
      seconds += step / _speedAt(i / _steps);
    }
    _seconds.add(seconds);
    lengthM = metres;
  }

  static const int _steps = 3600;
  static const double _metresPerDegree = 111195;

  final GeoPoint centre;

  /// Seconds into a lap at full pace, at each step round it.
  final List<double> _seconds = <double>[];

  late final double lengthM;

  /// A lap at full pace.
  double get lapSeconds => _seconds.last;

  /// Metres east and north of [centre], [share] of the way round.
  static (double, double) _at(double share, [double outwardM = 0]) {
    final double a = share * 2 * math.pi;
    final double r = 88 * (1 + 0.25 * math.cos(3 * a + 1)) + outwardM;
    return (1.4 * r * math.cos(a), r * math.sin(a));
  }

  /// Metres a second: slowest at six evenly spaced turns.
  static double _speedAt(double share) =>
      21 - 5 * math.cos(6 * share * 2 * math.pi - math.pi);

  static double _distance((double, double) a, (double, double) b) =>
      math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2));

  GeoPoint _geo((double, double) metres) => GeoPoint(
    latitude: centre.latitude + metres.$2 / _metresPerDegree,
    longitude:
        centre.longitude +
        metres.$1 /
            (_metresPerDegree * math.cos(centre.latitude * math.pi / 180)),
  );

  /// How far round the car is, [seconds] into a lap at full pace.
  double _shareAfter(double seconds) {
    int low = 0;
    int high = _steps;
    while (high - low > 1) {
      final int middle = (low + high) ~/ 2;
      _seconds[middle] <= seconds ? low = middle : high = middle;
    }
    final double span = _seconds[high] - _seconds[low];
    return (low + (seconds - _seconds[low]) / span) / _steps;
  }

  (double, double) _metresAfter(double seconds) =>
      _at(_shareAfter(seconds % lapSeconds));

  /// The car [seconds] into a lap driven at [pace] times full pace.
  CarState carAt(double seconds, {double pace = 1}) {
    const double step = 0.05;
    final double t = seconds * pace;
    final (double, double) before = _metresAfter(t - step);
    final (double, double) here = _metresAfter(t);
    final (double, double) after = _metresAfter(t + step);

    // Real seconds between the points, which a slower lap stretches.
    final double dt = step / pace;
    final (double, double) into = (
      (here.$1 - before.$1) / dt,
      (here.$2 - before.$2) / dt,
    );
    final (double, double) out = (
      (after.$1 - here.$1) / dt,
      (after.$2 - here.$2) / dt,
    );
    final (double, double) velocity = (
      (into.$1 + out.$1) / 2,
      (into.$2 + out.$2) / 2,
    );
    final (double, double) force = (
      (out.$1 - into.$1) / dt / 9.80665,
      (out.$2 - into.$2) / dt / 9.80665,
    );
    final double speed = _distance((0, 0), velocity);
    final (double, double) forward = (velocity.$1 / speed, velocity.$2 / speed);
    return CarState(
      position: _geo(here),
      speedMps: speed,
      headingDegrees:
          math.atan2(velocity.$1, velocity.$2) * 180 / math.pi % 360,
      longitudinalG: force.$1 * forward.$1 + force.$2 * forward.$2,
      lateralG: force.$1 * forward.$2 - force.$2 * forward.$1,
    );
  }

  /// A line 30 m wide across the track.
  List<double> _lineAcross(double share) {
    final GeoPoint inside = _geo(_at(share, -15));
    final GeoPoint outside = _geo(_at(share, 15));
    return <double>[
      inside.latitude,
      inside.longitude,
      outside.latitude,
      outside.longitude,
    ];
  }

  /// The layout as Perseus stores it. See `TrackGeometry` for the shapes.
  Map<String, Object?> layoutJson() => <String, Object?>{
    'name': 'Full',
    'is_default': true,
    'length_m': lengthM,
    'start_line': _lineAcross(0),
    'split_lines': <Object?>[_lineAcross(1 / 3), _lineAcross(2 / 3)],
    'corners': <Object?>[
      for (int turn = 0; turn < 6; turn++)
        if (_geo(_at((turn + 0.5) / 6)) case final GeoPoint p)
          <double>[p.latitude, p.longitude],
    ],
    'sample_driving_line': <String, Object?>{
      'closed': true,
      'points': <Object?>[
        for (int i = 0; i < 120; i++)
          if (_geo(_at(i / 120)) case final GeoPoint p)
            <String, double>{'lat': p.latitude, 'lng': p.longitude},
      ],
    },
  };
}

/// One session round a [TestCircuit]: part of an out-lap, some timed laps, and
/// a few seconds of the lap after them, which is never finished.
class TestDrive {
  TestDrive(this.circuit, {required this.paces});

  /// How much of a lap comes before the first crossing of the start line.
  static const double _outLapShare = 0.25;

  /// How long the car keeps going after the last lap.
  static const double _inLapSeconds = 4;

  final TestCircuit circuit;

  /// How quick each timed lap is, against a lap at full pace.
  final List<double> paces;

  double get outLapSeconds => circuit.lapSeconds * _outLapShare;

  /// The true time of each timed lap.
  List<double> get lapSeconds => <double>[
    for (final double pace in paces) circuit.lapSeconds / pace,
  ];

  double get bestLapSeconds => lapSeconds.reduce(math.min);

  Duration get duration => Duration(
    milliseconds:
        ((outLapSeconds +
                    lapSeconds.fold<double>(0, (double a, double b) => a + b) +
                    _inLapSeconds) *
                1000)
            .round(),
  );

  /// When timed lap [number], counted from 1, begins.
  Duration startOfLap(int number) => Duration(
    milliseconds:
        ((outLapSeconds +
                    lapSeconds
                        .take(number - 1)
                        .fold<double>(0, (double a, double b) => a + b)) *
                1000)
            .round(),
  );

  CarState carAt(Duration elapsed) {
    double t = elapsed.inMicroseconds / 1e6;
    if (t < outLapSeconds) {
      return circuit.carAt(circuit.lapSeconds - outLapSeconds + t);
    }
    t -= outLapSeconds;
    for (final double pace in paces) {
      final double lap = circuit.lapSeconds / pace;
      if (t < lap) return circuit.carAt(t, pace: pace);
      t -= lap;
    }
    return circuit.carAt(t);
  }

  /// Standing at the place the out-lap starts from.
  CarState get parked {
    final CarState start = carAt(Duration.zero);
    return CarState(
      position: start.position,
      speedMps: 0,
      headingDegrees: start.headingDegrees,
      longitudinalG: 0,
      lateralG: 0,
    );
  }
}

/// Plays a [TestDrive] in real time. Parked until [go].
class DriveClock {
  DriveClock(this.drive);

  final TestDrive drive;
  final Stopwatch _clock = Stopwatch();

  void go() => _clock.start();

  Duration get elapsed => _clock.elapsed;

  bool get isOver => elapsed >= drive.duration;

  CarState get car => _clock.isRunning ? drive.carAt(elapsed) : drive.parked;
}
