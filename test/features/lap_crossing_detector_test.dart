import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/measurements.dart';
import 'package:raceline/core/units/position_fix.dart';
import 'package:raceline/features/lap_timer/application/lap_crossing_detector.dart';
import 'package:raceline/services/api/models/track_geometry.dart';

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
    timestamp: origin.add(
      Duration(microseconds: (seconds * 1e6).round()),
    ),
    speedMph: speedMph,
    accuracyM: accuracyM,
    heading: heading,
  );
}

void main() {
  group('a clean crossing', () {
    test('is detected and interpolated between the straddling fixes', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      expect(detector.offer(fixAt(lng: -0.001, seconds: 0)), isNull);
      // Travels from -0.001 to +0.003 over one second, so the line at lng 0
      // is reached a quarter of the way through.
      final DateTime? crossing = detector.offer(
        fixAt(lng: 0.003, seconds: 1),
      );

      expect(crossing, isNotNull);
      expect(
        crossing!.difference(origin).inMilliseconds,
        closeTo(250, 2),
      );
    });

    test('the first fix alone never produces a crossing', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      expect(detector.offer(fixAt(lng: 0, seconds: 0)), isNull);
    });

    test('a lap that never reaches the line yields nothing', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.005, seconds: 0));
      expect(detector.offer(fixAt(lng: -0.004, seconds: 1)), isNull);
      expect(detector.offer(fixAt(lng: -0.003, seconds: 2)), isNull);
      expect(detector.lastCrossing, isNull);
    });

    test('works against a real seeded start line', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: realStartLine,
      );

      // Driving south-west to north-east across the line's midpoint.
      detector.offer(
        PositionFix(
          position: const GeoPoint(
            latitude: 39.23516,
            longitude: -77.96916,
          ),
          timestamp: origin,
          speedMph: 90,
          accuracyM: 4,
        ),
      );
      final DateTime? crossing = detector.offer(
        PositionFix(
          position: const GeoPoint(
            latitude: 39.23529,
            longitude: -77.96891,
          ),
          timestamp: origin.add(const Duration(seconds: 1)),
          speedMph: 90,
          accuracyM: 4,
        ),
      );

      expect(crossing, isNotNull);
    });
  });

  group('rejections', () {
    test('a second crossing inside the minimum lap interval is ignored', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1)), isNotNull);

      // GPS jitter bouncing back and forth over the line a second later.
      detector.offer(fixAt(lng: -0.001, seconds: 2));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 3)), isNull);
    });

    test('a crossing after the interval has elapsed is accepted', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1)), isNotNull);

      detector.offer(fixAt(lng: -0.001, seconds: 30));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 31)), isNotNull);
    });

    test('a wrong-way crossing is rejected', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      // Eastbound establishes the direction.
      detector.offer(fixAt(lng: -0.001, seconds: 0));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1)), isNotNull);

      // Westbound, well past the debounce window — rolling back down the
      // pit straight the wrong way is not a lap.
      detector.offer(fixAt(lng: 0.001, seconds: 60, heading: 270));
      expect(
        detector.offer(fixAt(lng: -0.001, seconds: 61, heading: 270)),
        isNull,
      );
    });

    test('a crossing below the minimum speed is rejected', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      // A car pushed across the line in the paddock.
      detector.offer(fixAt(lng: -0.001, seconds: 0, speedMph: 3));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1, speedMph: 3)), isNull);
    });

    test('a crossing on a low-accuracy fix is rejected', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      // A 60 m error can put the car on the wrong side of a 25 m line.
      detector.offer(fixAt(lng: -0.001, seconds: 0, accuracyM: 60));
      expect(
        detector.offer(fixAt(lng: 0.001, seconds: 1, accuracyM: 60)),
        isNull,
      );
    });

    test('an unreported accuracy is trusted rather than discarded', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0, accuracyM: null));
      expect(
        detector.offer(fixAt(lng: 0.001, seconds: 1, accuracyM: null)),
        isNotNull,
      );
    });

    test('an out-of-order fix is ignored', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.001, seconds: 10));
      // Arrives now but describes a moment already passed.
      expect(detector.offer(fixAt(lng: 0.001, seconds: 5)), isNull);
    });

    test('a rejected fix still advances the trace', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      // Too slow to count, but it is where the car is.
      detector.offer(fixAt(lng: -0.002, seconds: 0, speedMph: 2));
      detector.offer(fixAt(lng: -0.001, seconds: 1, speedMph: 2));
      // Now up to speed, and the segment from -0.001 crosses the line.
      expect(detector.offer(fixAt(lng: 0.001, seconds: 2)), isNotNull);
    });
  });

  group('configuration', () {
    test('honours a custom minimum lap interval', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
        minimumLapInterval: const Duration(seconds: 2),
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1)), isNotNull);

      detector.offer(fixAt(lng: -0.001, seconds: 4));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 5)), isNotNull);
    });

    test('honours a custom accuracy limit', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
        maximumAccuracy: const Distance.fromMetres(100),
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0, accuracyM: 60));
      expect(
        detector.offer(fixAt(lng: 0.001, seconds: 1, accuracyM: 60)),
        isNotNull,
      );
    });

    test('reset forgets the direction and the debounce window', () {
      final LapCrossingDetector detector = LapCrossingDetector(
        startLine: equatorGate,
      );

      detector.offer(fixAt(lng: -0.001, seconds: 0));
      expect(detector.offer(fixAt(lng: 0.001, seconds: 1)), isNotNull);

      detector.reset();
      expect(detector.lastCrossing, isNull);

      // Westbound is now allowed to set the direction, and the debounce
      // window is gone.
      detector.offer(fixAt(lng: 0.001, seconds: 2, heading: 270));
      expect(
        detector.offer(fixAt(lng: -0.001, seconds: 3, heading: 270)),
        isNotNull,
      );
    });
  });
}
