import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';

/// How much the slowest point of one turn moved over a session's clean laps.
@immutable
class CornerSpeedRange {
  const CornerSpeedRange({
    required this.number,
    required this.lowMph,
    required this.highMph,
  });

  /// Turns count from one.
  final int number;
  final double lowMph;
  final double highMph;

  double get gapMph => highMph - lowMph;
}

/// The turns whose slowest speed varied, most varied first.
List<CornerSpeedRange> cornerSpeedRanges(
  ApiSessionCorners corners, {
  required Set<int> cleanLaps,
}) {
  final Map<int, List<double>> byCorner = <int, List<double>>{};
  for (final ApiLapCorner c in corners.corners) {
    final double? slowest = c.minSpeedMph;
    if (slowest == null || !cleanLaps.contains(c.lapNumber)) continue;
    byCorner.putIfAbsent(c.cornerIndex, () => <double>[]).add(slowest);
  }
  return <CornerSpeedRange>[
    for (final MapEntry<int, List<double>> e in byCorner.entries)
      // A single pass has nothing to differ from.
      if (e.value.length > 1)
        CornerSpeedRange(
          number: e.key + 1,
          lowMph: e.value.reduce(math.min),
          highMph: e.value.reduce(math.max),
        ),
  ]..sort((CornerSpeedRange a, CornerSpeedRange b) {
    final int byGap = b.gapMph.compareTo(a.gapMph);
    return byGap != 0 ? byGap : a.number.compareTo(b.number);
  });
}
