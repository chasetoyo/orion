import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/grip_directions.dart';
import 'package:orion/services/api/models/session_analysis.dart';

void main() {
  ApiSessionGg gg(
    double Function(int sector) envelope, {
    double peakG = 1,
    bool aligned = true,
  }) => ApiSessionGg(
    sessionId: 's',
    aligned: aligned,
    peakG: peakG,
    roundness: 0.5,
    sectors: <ApiGgSector>[
      for (int k = 0; k < 16; k++)
        ApiGgSector(
          angleRad: (k + 0.5) * math.pi / 8,
          envelopeG: envelope(k),
          sampleCount: 40,
        ),
    ],
  );

  test('sectors pair up around each direction, wrapping at the top', () {
    final List<double> reached = gripByDirection(
      gg((int k) => k.toDouble()).sectors,
    );

    // 15 and 0 straddle straight acceleration; 1 and 2 are power + right.
    expect(reached, <double>[15, 2, 4, 6, 8, 10, 12, 14]);
  });

  test('the weakest direction is named', () {
    expect(
      weakestGrip(gg((int k) => k == 5 || k == 6 ? 0.3 : 1)),
      GripDirection.brakeRight,
    );
  });

  test('a car short on power is not a driver short on grip', () {
    expect(weakestGrip(gg((int k) => k <= 2 || k >= 13 ? 0.2 : 0.95)), isNull);
  });

  test('nothing is named without the car axes or a peak', () {
    double weak(int k) => k == 7 ? 0 : 0.3;
    expect(weakestGrip(gg(weak, aligned: false)), isNull);
    expect(weakestGrip(gg(weak, peakG: 0)), isNull);
  });

  test('a tap names the direction it points in', () {
    expect(directionAtOffset(0, -10), GripDirection.power);
    expect(directionAtOffset(10, 0), GripDirection.right);
    expect(directionAtOffset(0, 10), GripDirection.brake);
    expect(directionAtOffset(-10, 10), GripDirection.brakeLeft);
    expect(directionAtOffset(-10, -10), GripDirection.powerLeft);
  });

  test('time shares cover the whole session', () {
    expect(
      timeShareByDirection(gg((_) => 1).sectors),
      List<double>.filled(8, 0.125),
    );
    expect(
      timeShareByDirection(const <ApiGgSector>[]),
      List<double>.filled(8, 0),
    );
  });
}
