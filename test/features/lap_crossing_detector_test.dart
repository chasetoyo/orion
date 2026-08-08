import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_geometry.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/lap_crossing_detector.dart';
import 'package:orion/services/api/models/track_geometry.dart';

/// Summit Point's real start/finish line, copied from the seed migration via
/// `track_fixtures.dart` — about 25 m across, running roughly north-west.
const GeoSegment realStartLine = GeoSegment(
  a: GeoPoint(latitude: 39.23519136790488, longitude: -77.96889568240593),
  b: GeoPoint(latitude: 39.23525888732046, longitude: -77.96917999656151),
);

/// A line along the prime meridian, 0.001° either side of the equator.
/// Everything below drives east along the equator and crosses it at lng 0.
const GeoSegment equatorGate = GeoSegment(
  a: GeoPoint(latitude: -0.001, longitude: 0),
  b: GeoPoint(latitude: 0.001, longitude: 0),
);

final DateTime origin = DateTime.utc(2026, 7, 26, 12);

PositionFix fixAt({
  required double lng,
  required double seconds,
  double lat = 0,
  double speedMph = 80,
  double? accuracyM = 5,
  double heading = 90,
}) {
  return PositionFix(
    position: GeoPoint(latitude: lat, longitude: lng),
    timestamp: origin.add(Duration(microseconds: (seconds * 1e6).round())),
    speedMph: speedMph,
    accuracyM: accuracyM,
    heading: heading,
  );
}

/// Drives [fixes] past [detector] in order and collects every crossing.
///
/// Every fix is offered, including ones the detector will reject — a rejected
/// fix still advances the position the next crossing is measured from, and a
/// test that skipped them would be testing a trace the car never took.
List<DateTime> feed(LapCrossingDetector detector, List<PositionFix> fixes) {
  return <DateTime>[
    for (final PositionFix fix in fixes)
      if (detector.offer(fix) case final DateTime crossing) crossing,
  ];
}

void main() {
  group('a clean crossing', () {
    test('is detected and interpolated between the straddling fixes', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          // Travels from -0.001 to +0.003 over one second, so the line at
          // lng 0 is reached a quarter of the way through.
          fixAt(lng: 0.003, seconds: 1),
        ],
      );

      expect(crossings, hasLength(1));
      expect(
        crossings.single.difference(origin).inMilliseconds,
        closeTo(250, 2),
      );
    });

    test('the first fix alone never produces a crossing', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[fixAt(lng: 0, seconds: 0)],
      );

      expect(crossings, isEmpty);
    });

    test('a lap that never reaches the line yields nothing', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      final List<DateTime> crossings = feed(detector, <PositionFix>[
        fixAt(lng: -0.005, seconds: 0),
        fixAt(lng: -0.004, seconds: 1),
        fixAt(lng: -0.003, seconds: 2),
      ]);

      expect(crossings, isEmpty);
      expect(detector.lastCrossing, isNull);
    });

    test('works against a real seeded start line', () {
      PositionFix at(double lat, double lng, int seconds) => PositionFix(
        position: GeoPoint(latitude: lat, longitude: lng),
        timestamp: origin.add(Duration(seconds: seconds)),
        speedMph: 90,
        accuracyM: 4,
      );

      // Driving south-west to north-east across the line's midpoint.
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: realStartLine),
        <PositionFix>[at(39.23516, -77.96916, 0), at(39.23529, -77.96891, 1)],
      );

      expect(crossings, hasLength(1));
    });
  });

  group('rejections', () {
    test('a second crossing inside the minimum lap interval is ignored', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
          // GPS jitter bouncing back and forth over the line a second later.
          fixAt(lng: -0.001, seconds: 2),
          fixAt(lng: 0.001, seconds: 3),
        ],
      );

      expect(crossings, hasLength(1));
    });

    test('a crossing after the interval has elapsed is accepted', () {
      final List<DateTime> crossings =
          feed(LapCrossingDetector(startLine: equatorGate), <PositionFix>[
            fixAt(lng: -0.001, seconds: 0),
            fixAt(lng: 0.001, seconds: 1),
            fixAt(lng: -0.001, seconds: 30),
            fixAt(lng: 0.001, seconds: 31),
          ]);

      expect(crossings, hasLength(2));
    });

    test('a wrong-way crossing is rejected', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          // Eastbound establishes the direction.
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
          // Westbound, well past the debounce window — rolling back down the
          // pit straight the wrong way is not a lap.
          fixAt(lng: 0.001, seconds: 60, heading: 270),
          fixAt(lng: -0.001, seconds: 61, heading: 270),
        ],
      );

      expect(crossings, hasLength(1));
    });

    test('a crossing below the minimum speed is rejected', () {
      // A car pushed across the line in the paddock.
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 0, speedMph: 3),
          fixAt(lng: 0.001, seconds: 1, speedMph: 3),
        ],
      );

      expect(crossings, isEmpty);
    });

    test('a crossing on a low-accuracy fix is rejected', () {
      // A 60 m error can put the car on the wrong side of a 25 m line.
      final List<DateTime> crossings =
          feed(LapCrossingDetector(startLine: equatorGate), <PositionFix>[
            fixAt(lng: -0.001, seconds: 0, accuracyM: 60),
            fixAt(lng: 0.001, seconds: 1, accuracyM: 60),
          ]);

      expect(crossings, isEmpty);
    });

    test('an unreported accuracy is trusted rather than discarded', () {
      final List<DateTime> crossings =
          feed(LapCrossingDetector(startLine: equatorGate), <PositionFix>[
            fixAt(lng: -0.001, seconds: 0, accuracyM: null),
            fixAt(lng: 0.001, seconds: 1, accuracyM: null),
          ]);

      expect(crossings, hasLength(1));
    });

    test('an out-of-order fix is ignored', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 10),
          // Arrives now but describes a moment already passed.
          fixAt(lng: 0.001, seconds: 5),
        ],
      );

      expect(crossings, isEmpty);
    });

    test('a rejected fix still advances the trace', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        <PositionFix>[
          // Too slow to count, but it is where the car is.
          fixAt(lng: -0.002, seconds: 0, speedMph: 2),
          fixAt(lng: -0.001, seconds: 1, speedMph: 2),
          // Now up to speed, and the segment from -0.001 crosses the line.
          fixAt(lng: 0.001, seconds: 2),
        ],
      );

      expect(crossings, hasLength(1));
    });
  });

  group('an external receiver at 25 Hz', () {
    /// One second of 25 Hz eastbound driving, crossing the line mid-second.
    ///
    /// **The sub-second part of the timestamp is the point.** Every other test
    /// here samples at 1 Hz, where the seconds field alone tells fixes apart;
    /// a RaceBox delivers twenty-five a second, and the crossing lands
    /// somewhere inside one rather than obligingly on the tick. A source that
    /// reported whole seconds would make twenty-four of these twenty-five
    /// fixes look like duplicate deliveries of the same instant, and [offer]
    /// would discard the pair that straddles the line along with them.
    List<PositionFix> sweep({required int second}) {
      return <PositionFix>[
        for (int i = 0; i < 25; i++)
          PositionFix(
            position: GeoPoint(latitude: 0, longitude: -0.0005 + i * 0.00004),
            timestamp: origin.add(
              Duration(seconds: second, milliseconds: i * 40),
            ),
            speedMph: 80,
            accuracyM: 4,
            heading: 90,
          ),
      ];
    }

    test('detects the crossing once, not once per fix', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(startLine: equatorGate),
        sweep(second: 0),
      );

      expect(crossings, hasLength(1));
      // Halfway along a sweep that spans a second: the line at lng 0 sits
      // between the twelfth and thirteenth fix.
      expect(
        crossings.single.difference(origin).inMilliseconds,
        closeTo(480, 40),
      );
    });
  });

  group('the report it leaves behind', () {
    /// Feeds [fixes] and answers with the outcome the detector recorded for
    /// the last of them.
    LapCrossingOutcome outcomeAfter(
      List<PositionFix> fixes, {
      LapCrossingDetector? detector,
    }) {
      final LapCrossingDetector subject =
          detector ?? LapCrossingDetector(startLine: equatorGate);
      feed(subject, fixes);
      return subject.lastReport!.outcome;
    }

    test('is null until a fix has been offered', () {
      expect(LapCrossingDetector(startLine: equatorGate).lastReport, isNull);
    });

    test('names each rejection rather than a bare miss', () {
      expect(
        outcomeAfter(<PositionFix>[fixAt(lng: -0.001, seconds: 0)]),
        LapCrossingOutcome.firstFix,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 10),
          fixAt(lng: 0.001, seconds: 5),
        ]),
        LapCrossingOutcome.outOfOrder,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 0, accuracyM: 60),
          fixAt(lng: 0.001, seconds: 1, accuracyM: 60),
        ]),
        LapCrossingOutcome.inaccurate,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 0, speedMph: 3),
          fixAt(lng: 0.001, seconds: 1, speedMph: 3),
        ]),
        LapCrossingOutcome.tooSlow,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.005, seconds: 0),
          fixAt(lng: -0.004, seconds: 1),
        ]),
        LapCrossingOutcome.noIntersection,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
        ]),
        LapCrossingOutcome.crossed,
      );
    });

    test('tells the debounce apart from a wrong-way crossing', () {
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
          fixAt(lng: -0.001, seconds: 2),
          fixAt(lng: 0.001, seconds: 3),
        ]),
        LapCrossingOutcome.tooSoon,
      );
      expect(
        outcomeAfter(<PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
          fixAt(lng: 0.001, seconds: 60, heading: 270),
          fixAt(lng: -0.001, seconds: 61, heading: 270),
        ]),
        LapCrossingOutcome.wrongWay,
      );
    });

    test('measures how far the car is from the line', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      // 0.001° of longitude on the equator is about 111 m.
      feed(detector, <PositionFix>[fixAt(lng: -0.001, seconds: 0)]);
      expect(detector.lastReport!.distanceToLine.metres, closeTo(111, 1));

      feed(detector, <PositionFix>[fixAt(lng: 0, seconds: 1)]);
      expect(detector.lastReport!.distanceToLine.metres, closeTo(0, 0.5));
    });

    test('carries the fix that was judged, not the one before it', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );
      feed(detector, <PositionFix>[
        fixAt(lng: -0.002, seconds: 0),
        fixAt(lng: -0.001, seconds: 1, speedMph: 42, accuracyM: 7),
      ]);

      final LapCrossingReport report = detector.lastReport!;
      expect(report.at, origin.add(const Duration(seconds: 1)));
      expect(report.speedMph, 42);
      expect(report.accuracyM, 7);
    });

    test('places the crossing on the line, not at a fix', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );
      feed(detector, <PositionFix>[
        fixAt(lng: -0.001, seconds: 0),
        // Neither fix is anywhere near the line: the crossing sits a quarter
        // of the way along the segment between them.
        fixAt(lng: 0.003, seconds: 1),
      ]);

      final GeoPoint point = detector.lastReport!.crossingPoint!;
      expect(point.longitude, closeTo(0, 1e-9));
      expect(
        distanceToSegment(
          point: point,
          a: equatorGate.a,
          b: equatorGate.b,
        ).metres,
        closeTo(0, 0.01),
      );
    });

    test('has no crossing point when nothing was crossed', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );
      feed(detector, <PositionFix>[
        fixAt(lng: -0.005, seconds: 0),
        fixAt(lng: -0.004, seconds: 1),
      ]);

      expect(detector.lastReport!.crossingPoint, isNull);
      expect(detector.lastAcceptedReport, isNull);
    });

    test('measures the gap the crossing had to be guessed inside', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );
      feed(detector, <PositionFix>[
        fixAt(lng: -0.001, seconds: 0),
        fixAt(lng: 0.001, seconds: 1),
      ]);

      final LapCrossingReport report = detector.lastReport!;
      // 0.002° of longitude on the equator, in one second.
      expect(report.stride!.metres, closeTo(222, 2));
      expect(report.interval, const Duration(seconds: 1));
      expect(report.previousDistanceToLine!.metres, closeTo(111, 1));
      expect(report.distanceToLine.metres, closeTo(111, 1));
    });

    test('keeps the last accepted crossing after the fix has gone by', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );
      feed(detector, <PositionFix>[
        fixAt(lng: -0.001, seconds: 0),
        fixAt(lng: 0.001, seconds: 1),
        // Driving away again: the latest report is an ordinary miss, but the
        // crossing is still the thing worth reading.
        fixAt(lng: 0.003, seconds: 2),
        fixAt(lng: 0.005, seconds: 3),
      ]);

      expect(detector.lastReport!.outcome, LapCrossingOutcome.noIntersection);

      final LapCrossingReport accepted = detector.lastAcceptedReport!;
      expect(accepted.outcome, LapCrossingOutcome.crossed);
      expect(accepted.crossingPoint!.longitude, closeTo(0, 1e-9));
      // The interpolated instant is halfway between the two fixes; `at` is the
      // later of the pair, which is when the detector found out. Confusing the
      // two is worth half a second of apparent start-line error.
      expect(accepted.crossedAt, origin.add(const Duration(milliseconds: 500)));
      expect(accepted.at, origin.add(const Duration(seconds: 1)));
    });

    test('counts accepted crossings and nothing else', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      expect(detector.crossingCount, 0);
      feed(detector, <PositionFix>[
        fixAt(lng: -0.001, seconds: 0),
        fixAt(lng: 0.001, seconds: 1),
        // Bounced back over the line inside the debounce window: rejected, and
        // so not counted.
        fixAt(lng: -0.001, seconds: 2),
        fixAt(lng: 0.001, seconds: 3),
        fixAt(lng: -0.001, seconds: 30),
        fixAt(lng: 0.001, seconds: 31),
      ]);

      expect(detector.crossingCount, 2);

      detector.reset();
      expect(detector.crossingCount, 0);
      expect(detector.lastReport, isNull);
    });
  });

  group('configuration', () {
    test('honours a custom minimum lap interval', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(
          startLine: equatorGate,
          minimumLapInterval: const Duration(seconds: 2),
        ),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
          fixAt(lng: -0.001, seconds: 4),
          fixAt(lng: 0.001, seconds: 5),
        ],
      );

      expect(crossings, hasLength(2));
    });

    test('honours a custom accuracy limit', () {
      final List<DateTime> crossings = feed(
        LapCrossingDetector(
          startLine: equatorGate,
          maximumAccuracy: const Distance.fromMetres(100),
        ),
        <PositionFix>[
          fixAt(lng: -0.001, seconds: 0, accuracyM: 60),
          fixAt(lng: 0.001, seconds: 1, accuracyM: 60),
        ],
      );

      expect(crossings, hasLength(1));
    });

    test('reset forgets the direction and the debounce window', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      expect(
        feed(detector, <PositionFix>[
          fixAt(lng: -0.001, seconds: 0),
          fixAt(lng: 0.001, seconds: 1),
        ]),
        hasLength(1),
      );

      detector.reset();
      expect(detector.lastCrossing, isNull);

      // Westbound is now allowed to set the direction, and the debounce
      // window is gone.
      expect(
        feed(detector, <PositionFix>[
          fixAt(lng: 0.001, seconds: 2, heading: 270),
          fixAt(lng: -0.001, seconds: 3, heading: 270),
        ]),
        hasLength(1),
      );
    });
  });
}
