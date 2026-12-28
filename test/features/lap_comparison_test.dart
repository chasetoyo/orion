import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/ghost_lap.dart';
import 'package:orion/services/database/stored_session.dart';

void main() {
  test('a compared lap lands on the replayed lap\'s clock, place by place', () {
    // The same road in 10 s, at a steady speed.
    final GhostLap ghost = GhostLap.from(<StoredSample>[
      for (int i = 0; i <= 4; i++)
        StoredSample(
          id: '$i',
          sessionId: 's',
          elapsedS: 100 + i * 2.5,
          lat: 0,
          lng: i * 0.001,
        ),
    ])!;
    // Slow through the first half (15 s), then level with it (5 s).
    final LapComparison comparison = LapComparison.of(
      ghost,
      elapsedS: const <double>[0, 7.5, 15, 17.5, 20],
      metres: const <double>[0, 25, 50, 75, 100],
    );

    final List<double> expected = <double>[0, 7.5, 15, 17.5, 20];
    for (int i = 0; i < expected.length; i++) {
      expect(comparison.atS[i], closeTo(expected[i], 0.001));
    }
    expect(ghost.gapMsAt(share: 0.5, seconds: 15), closeTo(10000, 1));
    expect(ghost.gapMsAt(share: 1, seconds: 20), closeTo(10000, 1));
  });
}
