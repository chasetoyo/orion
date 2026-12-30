import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/grip_directions.dart';
import 'package:orion/services/api/models/session_analysis.dart';

void main() {
  ApiSessionGg gg(double Function(int sector) envelope) => ApiSessionGg(
    sessionId: 's',
    aligned: true,
    peakG: 1,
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

  test('a tap names the direction it points in', () {
    expect(directionAtOffset(0, -10), GripDirection.power);
    expect(directionAtOffset(10, 0), GripDirection.right);
    expect(directionAtOffset(0, 10), GripDirection.brake);
    expect(directionAtOffset(-10, 10), GripDirection.brakeLeft);
    expect(directionAtOffset(-10, -10), GripDirection.powerLeft);
  });
}
