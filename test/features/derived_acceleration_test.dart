import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/position_fix.dart';
import 'package:raceline/features/lap_timer/application/derived_acceleration.dart';

final DateTime origin = DateTime.utc(2026, 7, 26, 12);

PositionFix fix({
  required double seconds,
  double? speedMph = 60,
  double? heading = 0,
}) {
  return PositionFix(
    // Position is irrelevant here: the estimate comes from speed and heading,
    // not from where the car is.
    position: const GeoPoint(latitude: 0, longitude: 0),
    timestamp: origin.add(Duration(microseconds: (seconds * 1e6).round())),
    speedMph: speedMph,
    heading: heading,
  );
}

void main() {
  group('longitudinal', () {
    test('is zero at a steady speed', () {
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0),
        current: fix(seconds: 1),
      );

      expect(g.longitudinalG, closeTo(0, 1e-9));
    });

    test('is positive under acceleration', () {
      // 0 to 60 mph in one second is 26.8 m/s², about 2.7 G. 60 is the
      // helper's default speed.
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0, speedMph: 0),
        current: fix(seconds: 1),
      );

      expect(g.longitudinalG, closeTo(2.73, 0.02));
    });

    test('is negative under braking', () {
      // From the helper's default 60 mph to a standstill in one second.
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0),
        current: fix(seconds: 1, speedMph: 0),
      );

      expect(g.longitudinalG, closeTo(-2.73, 0.02));
    });
  });

  group('lateral', () {
    test('is zero on a straight', () {
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0),
        current: fix(seconds: 1),
      );

      expect(g.lateralG, closeTo(0, 1e-9));
    });

    test('matches v squared over r on a known-radius arc', () {
      // 60 mph is 26.82 m/s. Turning through 30° in one second is a rate of
      // 0.5236 rad/s, which is a radius of 51.2 m, so a = v²/r = 14.05 m/s²,
      // about 1.43 G. The implementation computes v·dθ/dt, which is the same
      // quantity — this asserts they agree.
      const double speedMs = 60 * 0.44704;
      const double turnRate = 30 * math.pi / 180;
      const double expectedG = speedMs * turnRate / 9.80665;

      // The helper's default heading is 0, i.e. due north.
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0),
        current: fix(seconds: 1, heading: 30),
      );

      expect(g.lateralG, closeTo(expectedG, 1e-6));
      expect(g.lateralG, closeTo(1.43, 0.02));
    });

    test('a left turn is the negative of a right turn', () {
      final DerivedAcceleration right = derivedAcceleration(
        previous: fix(seconds: 0),
        current: fix(seconds: 1, heading: 30),
      );
      final DerivedAcceleration left = derivedAcceleration(
        previous: fix(seconds: 0, heading: 30),
        current: fix(seconds: 1),
      );

      expect(left.lateralG, closeTo(-right.lateralG, 1e-9));
    });

    test('crossing north does not invent a 359 degree turn', () {
      // The bug this guards: 350° to 10° is a 20° right turn, not a 340°
      // left one, and getting it wrong produces an absurd load exactly where
      // the trace is straightest.
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0, heading: 350),
        current: fix(seconds: 1, heading: 10),
      );

      expect(g.lateralG, greaterThan(0));
      expect(g.lateralG.abs(), lessThan(1.5));
    });

    test('is zero below walking pace, where heading is noise', () {
      // A stationary phone swings its reported heading through tens of
      // degrees a second.
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0, speedMph: 1),
        current: fix(seconds: 1, speedMph: 1, heading: 90),
      );

      expect(g.lateralG, 0);
    });
  });

  group('degenerate input', () {
    test('is zero when speed is unreported', () {
      expect(
        derivedAcceleration(
          previous: fix(seconds: 0, speedMph: null),
          current: fix(seconds: 1),
        ).longitudinalG,
        0,
      );
    });

    test('is zero when no time passed', () {
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 1, speedMph: 0),
        current: fix(seconds: 1),
      );

      expect(g.longitudinalG, 0);
      expect(g.lateralG, 0);
    });

    test('lateral is zero when heading is unreported, longitudinal is not', () {
      final DerivedAcceleration g = derivedAcceleration(
        previous: fix(seconds: 0, speedMph: 40, heading: null),
        current: fix(seconds: 1, heading: null),
      );

      expect(g.lateralG, 0);
      expect(g.longitudinalG, greaterThan(0));
    });
  });
}
