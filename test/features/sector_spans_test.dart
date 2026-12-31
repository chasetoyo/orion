import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/sector_spans.dart';
import 'package:orion/services/api/models/session_analysis.dart';

void main() {
  /// Five sectors of ten seconds each.
  List<(int, int, int?, bool)> spans(List<int> timed, {int? lapMs = 50000}) =>
      <(int, int, int?, bool)>[
        for (final SectorSpan s in sectorSpans(
          <ApiLapSegment>[
            for (final int i in timed)
              ApiLapSegment(
                id: '$i',
                lapId: 'lap',
                sessionId: 'session',
                segmentIndex: i,
                entryOffsetMs: i * 10000,
                durationMs: 10000,
                lapNumber: 1,
              ),
          ],
          count: 5,
          lapMs: lapMs,
        ))
          (s.first, s.last, s.ms, s.isTimed),
      ];

  test('a dropout joins the sectors either side of it', () {
    expect(spans(<int>[0, 3, 4]), <(int, int, int?, bool)>[
      (0, 0, 10000, true),
      (1, 2, 20000, false),
      (3, 3, 10000, true),
      (4, 4, 10000, true),
    ]);
  });

  test('the gap can be at the start, the end, or both', () {
    expect(spans(<int>[2]), <(int, int, int?, bool)>[
      (0, 1, 20000, false),
      (2, 2, 10000, true),
      (3, 4, 20000, false),
    ]);
  });

  test('a missing last sector is what is left of the lap', () {
    expect(spans(<int>[0, 1, 2, 3], lapMs: 51200).last, (4, 4, 11200, false));
  });

  test('there is no time without a lap time that fits', () {
    expect(spans(<int>[0, 1, 2], lapMs: null).last, (3, 4, null, false));
    expect(spans(<int>[0, 1, 2], lapMs: 29000).last, (3, 4, null, false));
  });
}
