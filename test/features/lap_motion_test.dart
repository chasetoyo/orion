import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/ghost_lap.dart';
import 'package:orion/features/sessions/application/lap_motion.dart';
import 'package:orion/services/database/stored_session.dart';

const double _metresPerDegree = 111195;

/// A row [north] metres up a straight road.
StoredSample _row(
  double seconds,
  double north, {
  bool fix = true,
  double mph = 60,
}) => StoredSample(
  id: '$seconds',
  sessionId: 's',
  elapsedS: seconds,
  lat: north / _metresPerDegree,
  lng: 0,
  gpsUpdate: fix,
  speedMph: mph,
);

/// A car speeding up through 10 s, fixed once a second from 0.4 s in, with
/// five rows a second repeating the last fix.
List<StoredSample> _held({bool Function(bool fresh)? flag}) => <StoredSample>[
  for (int i = 0; i <= 50; i++)
    if (((i - 2) / 5).floor() + 0.4 case final double at)
      _row(
        100 + i / 5,
        20 * at + 2 * at * at,
        fix: (flag ?? (bool fresh) => fresh)(i % 5 == 2),
      ),
];

double _north(GeoPoint p) => p.latitude * _metresPerDegree;

void main() {
  /// How far the car moves in each sixtieth of a second.
  List<double> frames(LapMotion motion, {double from = 0, double to = 10}) =>
      <double>[
        for (double t = from; t < to; t += 1 / 60)
          motion.metresAt(t + 1 / 60) - motion.metresAt(t),
      ];

  for (final (String name, bool Function(bool)? flag)
      in <(String, bool Function(bool)?)>[
        ('fixes flagged', null),
        ('every row flagged', (_) => true),
        ('no row flagged', (_) => false),
      ]) {
    test('a car between two fixes keeps moving: $name', () {
      final LapMotion motion = LapMotion.of(_held(flag: flag));
      final List<double> steps = frames(motion);
      for (int i = 1; i < steps.length; i++) {
        // 20 m/s and up is at least a third of a metre a frame.
        expect(steps[i], greaterThan(0.3));
        // A held place used to come out as one step of twenty metres.
        expect((steps[i] - steps[i - 1]).abs(), lessThan(0.02));
      }
      // It is still where the receiver said it was.
      final double start = _north(motion.pointAt(0));
      expect(start + motion.metresAt(5.4), closeTo(20 * 5.4 + 2 * 29.16, 0.5));
    });
  }

  test('a fix on every row is played as recorded', () {
    final List<StoredSample> rows = <StoredSample>[
      for (int i = 0; i <= 100; i++) _row(i / 10, 3.0 * i),
    ];
    final LapMotion motion = LapMotion.of(rows);
    expect(motion.fixCount, 101);
    for (int i = 0; i < rows.length; i++) {
      expect(motion.metres[i], closeTo(3.0 * i, 0.01));
      expect(_north(motion.positions[i]), closeTo(3.0 * i, 0.01));
    }
  });

  test('a car that stopped stays stopped', () {
    final LapMotion motion = LapMotion.of(<StoredSample>[
      _row(0, 0),
      _row(1, 20),
      _row(2, 30, mph: 0),
      _row(3, 30, mph: 0),
      _row(4, 30, mph: 0),
      _row(5, 40, mph: 20),
    ]);
    expect(motion.metresAt(3.7), closeTo(motion.metresAt(2.2), 0.01));
    expect(frames(motion, to: 5).every((double step) => step > -1e-9), isTrue);
  });

  test('a long dropout is crossed straight, without a made up bend', () {
    final LapMotion motion = LapMotion.of(<StoredSample>[
      _row(0, 0),
      _row(1, 30),
      const StoredSample(
        id: 'far',
        sessionId: 's',
        elapsedS: 20,
        lat: 30 / _metresPerDegree,
        lng: 500 / _metresPerDegree,
        gpsUpdate: true,
        speedMph: 60,
      ),
    ]);
    expect(_north(motion.pointAt(280)), closeTo(30, 0.01));
  });

  test('two rows in one place, or at one moment, do not break it', () {
    expect(
      LapMotion.of(<StoredSample>[_row(0, 5), _row(1, 5)]).metres,
      <double>[0, 0],
    );
    expect(
      LapMotion.of(<StoredSample>[
        _row(0, 0),
        _row(0, 5),
      ]).metres.every((double m) => m.isFinite),
      isTrue,
    );
  });

  test('a compared lap still takes as long as it was timed', () {
    expect(GhostLap.from(_held())!.durationMs, 10000);
    expect(GhostLap.from(_held(), durationMs: 9876)!.durationMs, 9876);
  });
}
