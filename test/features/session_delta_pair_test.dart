import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/session_delta_controller.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/stored_session.dart';

StoredLap _lap(int n, int? ms, [LapQuality q = LapQuality.clean]) => StoredLap(
  id: 'lap-$n',
  sessionId: 's',
  lapNumber: n,
  quality: q,
  durationMs: ms,
);

void main() {
  test('the last lap being the best compares it with the next quickest', () {
    expect(
      sessionBestSelfComparisonPair(<StoredLap>[
        _lap(0, 30000, LapQuality.out),
        _lap(1, 80000),
        _lap(2, 78000),
        _lap(3, 76000),
      ]),
      (3, 2),
    );
  });

  test('a picked lap that is the best gets the same treatment', () {
    expect(
      sessionBestSelfComparisonPair(<StoredLap>[
        _lap(1, 76000),
        _lap(2, 78000),
        _lap(3, 80000),
      ], lapNumber: 1),
      (1, 2),
    );
  });

  test('leaves the server defaults alone when they differ', () {
    expect(
      sessionBestSelfComparisonPair(<StoredLap>[
        _lap(1, 76000),
        _lap(2, 78000),
      ]),
      isNull,
    );
  });

  test('ignores laps that are not clean or not closed', () {
    expect(
      sessionBestSelfComparisonPair(<StoredLap>[
        _lap(1, 70000, LapQuality.incident),
        _lap(2, 78000),
        _lap(3, null),
      ]),
      isNull,
    );
  });
}
