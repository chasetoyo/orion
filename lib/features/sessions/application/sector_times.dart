import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';
import 'score_notes.dart';

/// One sector across a session: every lap's time through it, and what the
/// clean laps say about it.
@immutable
class SectorTimes {
  const SectorTimes._({
    required this.index,
    required this.byLap,
    required this.clean,
  });

  /// Zero-based, as Perseus counts them.
  final int index;

  /// Every lap that has a time here, by lap number.
  final Map<int, int> byLap;

  /// The clean laps' times, in lap order. Never empty.
  final List<int> clean;

  /// What the track calls it: sectors count from one.
  int get number => index + 1;

  int get bestMs => clean.reduce(math.min);
  int get worstMs => clean.reduce(math.max);

  double get meanMs => clean.reduce((int a, int b) => a + b) / clean.length;

  /// One standard deviation. Null for a single lap, which has no spread.
  double? get spreadMs {
    if (clean.length < 2) return null;
    final double mean = meanMs;
    double sum = 0;
    for (final int ms in clean) {
      sum += (ms - mean) * (ms - mean);
    }
    return math.sqrt(sum / (clean.length - 1));
  }

  /// What [lapNumber] lost here to the best clean lap.
  int? lostMs(int? lapNumber) => switch (byLap[lapNumber]) {
    // A lap that doesn't count can still have been the quickest here.
    final int ms => math.max(0, ScoreNotes.gapMs(ms, bestMs)),
    null => null,
  };

  /// The clean laps' mean at the end of the session less the mean at the
  /// start, over [count] laps each. Negative is quicker by the end.
  int? changeMs(int count) {
    if (count < 1 || clean.length < count * 2) return null;
    double mean(Iterable<int> times) =>
        times.reduce((int a, int b) => a + b) / count;
    return (mean(clean.skip(clean.length - count)) - mean(clean.take(count)))
        .round();
  }
}

/// Every sector a clean lap was timed through, in track order. Empty on a
/// layout with nothing to split the lap by.
List<SectorTimes> sectorTimes(
  ApiSessionSegments segments, {
  required Set<int> cleanLaps,
}) {
  final Map<int, Map<int, int>> bySector = <int, Map<int, int>>{};
  for (final ApiLapSegment s in segments.segments) {
    bySector.putIfAbsent(s.segmentIndex, () => <int, int>{})[s.lapNumber] =
        s.durationMs;
  }
  final List<SectorTimes> out = <SectorTimes>[];
  for (final int index in bySector.keys.toList()..sort()) {
    final Map<int, int> byLap = bySector[index]!;
    final List<int> clean = <int>[
      for (final int lap in cleanLaps.toList()..sort()) ?byLap[lap],
    ];
    if (clean.isEmpty) continue;
    out.add(SectorTimes._(index: index, byLap: byLap, clean: clean));
  }
  return out;
}
