import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/lap_timer/application/lap_prediction.dart';

const int steps = 400;

/// A round track of about 2 km, [share] of the way round. [wide] moves the car
/// that many metres outside the usual line.
GeoPoint onTrack(double share, {double wide = 0}) {
  final double radius = (320 + wide) / 111195;
  final double angle = share * 2 * math.pi;
  return GeoPoint(
    latitude: radius * math.sin(angle),
    longitude: radius * math.cos(angle),
  );
}

Duration seconds(double value) => Duration(microseconds: (value * 1e6).round());

/// Drives from the line to [until], at [paceAt] seconds a lap for each part.
void drive(
  LapPredictor predictor, {
  required double Function(double share) paceAt,
  double until = 1,
  double wide = 0,
}) {
  predictor.startLap(onTrack(0));
  double elapsed = 0;
  final int last = (steps * until).round();
  for (int i = 1; i <= last; i++) {
    elapsed += paceAt(i / steps) / steps;
    if (i == steps) {
      predictor.finishLap(onTrack(1), seconds(elapsed));
    } else {
      predictor.addFix(onTrack(i / steps, wide: wide), seconds(elapsed));
    }
  }
}

void lap(LapPredictor predictor, double time) =>
    drive(predictor, paceAt: (_) => time);

double? predicted(LapPredictor predictor) {
  final Duration? value = predictor.predict();
  return value == null ? null : value.inMicroseconds / 1e6;
}

DrivenLap bestLap(double time) => DrivenLap(
  lapTime: seconds(time),
  fixes: <LapFix>[
    for (int i = 0; i <= steps; i++)
      (position: onTrack(i / steps), elapsed: seconds(time * i / steps)),
  ],
);

void main() {
  test('says nothing on a first lap with no personal best', () {
    final LapPredictor predictor = LapPredictor();
    drive(predictor, paceAt: (_) => 60, until: 0.5);
    expect(predictor.predict(), isNull);
  });

  test('one finished lap is enough to predict the next', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    drive(predictor, paceAt: (_) => 60, until: 0.5);
    expect(predicted(predictor), closeTo(60, 0.1));
  });

  test('says nothing until the lap is under way', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    drive(predictor, paceAt: (_) => 60, until: 0.03);
    expect(predictor.predict(), isNull);
  });

  test('time lost in one corner is added, not multiplied', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    // Three seconds lost in the first tenth, then back to the usual pace.
    drive(
      predictor,
      paceAt: (double share) => share <= 0.1 ? 90 : 60,
      until: 0.5,
    );
    expect(predicted(predictor), closeTo(63, 0.1));
  });

  test('pace over the last stretch carries on a little', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    drive(predictor, paceAt: (_) => 63, until: 0.5);
    // 31.5 s gone, and the 30 s left stretched by a fifth of the 5%.
    expect(predicted(predictor), closeTo(61.8, 0.1));
  });

  test('averages the quickest three laps', () {
    final LapPredictor predictor = LapPredictor();
    for (final double time in <double>[64, 60, 61, 62]) {
      lap(predictor, time);
    }
    drive(predictor, paceAt: (_) => 61, until: 0.5);
    expect(predicted(predictor), closeTo(61, 0.1));
  });

  test('a much slower lap is not averaged in', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    lap(predictor, 80);
    drive(predictor, paceAt: (_) => 60, until: 0.5);
    expect(predicted(predictor), closeTo(60, 0.1));
  });

  test('a wide line does not move the prediction', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    // Eight metres out all the way round is 50 m further driven.
    drive(predictor, paceAt: (_) => 60, until: 0.95, wide: 8);
    expect(predicted(predictor), closeTo(60, 0.1));
  });

  test('goes quiet off the track, and comes back with the car', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    drive(predictor, paceAt: (_) => 60, until: 0.5);

    predictor.addFix(onTrack(0.51, wide: 100), seconds(30.6));
    expect(predictor.predict(), isNull);

    predictor.addFix(onTrack(0.55), seconds(33));
    expect(predicted(predictor), closeTo(60, 0.2));
  });

  test('a stopped car keeps adding time', () {
    final LapPredictor predictor = LapPredictor();
    lap(predictor, 60);
    drive(predictor, paceAt: (_) => 60, until: 0.5);
    for (int i = 1; i <= 20; i++) {
      predictor.addFix(onTrack(0.5), seconds(30.0 + i));
    }
    expect(predicted(predictor), closeTo(80, 0.5));
  });

  test('a lap with a hole in it is never a reference', () {
    final LapPredictor predictor = LapPredictor()
      ..startLap(onTrack(0))
      ..addFix(onTrack(0.1), seconds(6))
      ..finishLap(onTrack(1), seconds(60));
    drive(predictor, paceAt: (_) => 60, until: 0.5);
    expect(predictor.predict(), isNull);
  });

  group('a personal best', () {
    test('covers the first lap, scaled by how today compares', () {
      final LapPredictor predictor = LapPredictor(personalBest: bestLap(60));
      drive(predictor, paceAt: (_) => 63, until: 0.2);
      expect(predictor.predict(), isNull);

      drive(predictor, paceAt: (_) => 63, until: 0.5);
      expect(predicted(predictor), closeTo(63, 0.1));
    });

    test('gives way to the first lap of the session, even a slower one', () {
      final LapPredictor predictor = LapPredictor(personalBest: bestLap(60));
      lap(predictor, 66);
      drive(predictor, paceAt: (_) => 66, until: 0.5);
      expect(predicted(predictor), closeTo(66, 0.1));
    });
  });
}
