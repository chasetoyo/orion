import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/features/lap_timer/application/live_delta.dart';

/// Roughly 11.1 m at the equator, so a step of one is a convenient
/// "about 11 metres further on".
const double stepDegrees = 0.0001;

GeoPoint at(int step) =>
    GeoPoint(latitude: 0, longitude: step * stepDegrees);

/// A trace covering [steps] equal distances, one per [secondsPerStep].
LapTrace uniformLap({
  required int steps,
  double secondsPerStep = 1,
  double startSeconds = 0,
}) {
  final LapTrace trace = LapTrace();
  for (int i = 0; i <= steps; i++) {
    trace.add(
      at(i),
      Duration(
        microseconds: ((startSeconds + i * secondsPerStep) * 1e6).round(),
      ),
    );
  }
  return trace;
}

void main() {
  group('LapTrace', () {
    test('is unusable until it has two points', () {
      final LapTrace trace = LapTrace();
      expect(trace.isUsable, isFalse);

      trace.add(at(0), Duration.zero);
      expect(trace.isUsable, isFalse);

      trace.add(at(1), const Duration(seconds: 1));
      expect(trace.isUsable, isTrue);
    });

    test('accumulates distance along the path', () {
      final LapTrace trace = uniformLap(steps: 10);

      // Ten steps of about 11.1 m.
      expect(trace.distanceMetres, closeTo(111.3, 1));
    });

    test('the first point anchors elapsed time without adding distance', () {
      final LapTrace trace = LapTrace();
      // A lap begins at an interpolated line crossing, so its first fix
      // arrives a fraction of a second later — not at zero.
      trace.add(at(0), const Duration(milliseconds: 120));
      trace.add(at(1), const Duration(milliseconds: 1120));

      expect(trace.distanceMetres, greaterThan(0));
      expect(trace.timeAtDistance(0), const Duration(milliseconds: 120));
    });

    test('interpolates the time at a distance between two points', () {
      final LapTrace trace = uniformLap(steps: 10);
      final double halfway = trace.distanceMetres / 2;

      expect(
        trace.timeAtDistance(halfway)!.inMilliseconds,
        closeTo(5000, 20),
      );
    });

    test('clamps below the start and past the end', () {
      final LapTrace trace = uniformLap(steps: 10);

      expect(trace.timeAtDistance(-50), Duration.zero);
      // Past the end returns the final time rather than null: running wider
      // than the reference means genuinely being behind where it finished.
      expect(trace.timeAtDistance(99999), const Duration(seconds: 10));
    });

    test('answers nothing when it has nothing to say', () {
      expect(LapTrace().timeAtDistance(10), isNull);
    });
  });

  group('liveDelta', () {
    test('is null with no reference lap', () {
      expect(
        liveDelta(reference: null, current: uniformLap(steps: 5)),
        isNull,
      );
    });

    test('is null before the current lap has moved', () {
      expect(
        liveDelta(reference: uniformLap(steps: 10), current: LapTrace()),
        isNull,
      );
    });

    test('is zero when the current lap matches the reference exactly', () {
      final Duration? delta = liveDelta(
        reference: uniformLap(steps: 10),
        current: uniformLap(steps: 5),
      );

      expect(delta!.inMilliseconds, closeTo(0, 20));
    });

    test('is negative when ahead of the reference', () {
      // Same ground covered in half the time.
      final Duration? delta = liveDelta(
        reference: uniformLap(steps: 10),
        current: uniformLap(steps: 5, secondsPerStep: 0.5),
      );

      expect(delta!.inMilliseconds, closeTo(-2500, 20));
    });

    test('is positive when behind the reference', () {
      final Duration? delta = liveDelta(
        reference: uniformLap(steps: 10),
        current: uniformLap(steps: 5, secondsPerStep: 1.5),
      );

      expect(delta!.inMilliseconds, closeTo(2500, 20));
    });

    test('compares by distance, not by time', () {
      // The reference dawdles through the first half and flies through the
      // second. Judged on time alone the current lap would look ahead at the
      // five-second mark; judged on distance covered it is behind, which is
      // the honest reading.
      final LapTrace reference = LapTrace();
      for (int i = 0; i <= 5; i++) {
        reference.add(at(i), Duration(milliseconds: i * 1500));
      }
      for (int i = 6; i <= 10; i++) {
        reference.add(at(i), Duration(milliseconds: 7500 + (i - 5) * 500));
      }

      // Current lap: uniform 1 s per step, five steps in.
      final LapTrace current = uniformLap(steps: 5);

      // Reference reached step 5 at 7.5 s; current is there at 5 s.
      final Duration? delta = liveDelta(
        reference: reference,
        current: current,
      );
      expect(delta!.inMilliseconds, closeTo(-2500, 20));
    });

    test('a lap running wider than the reference keeps reporting a gap', () {
      final LapTrace reference = uniformLap(steps: 5);
      // Twice the distance, so well past where the reference ended.
      final LapTrace current = uniformLap(steps: 10);

      final Duration? delta = liveDelta(
        reference: reference,
        current: current,
      );

      // Reference finished at 5 s; the current lap has been going 10 s and is
      // still out there.
      expect(delta!.inMilliseconds, closeTo(5000, 20));
    });
  });
}
