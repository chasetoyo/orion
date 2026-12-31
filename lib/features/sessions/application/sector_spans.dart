import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';

/// One sector a lap was timed through, or the neighbours whose times ran
/// together because the GPS was lost at the line between them.
@immutable
class SectorSpan {
  const SectorSpan({
    required this.first,
    required this.last,
    required this.ms,
    required this.isTimed,
  });

  /// Zero-based, as Perseus counts them. The same for a single sector.
  final int first;
  final int last;

  /// Null when there is nothing to work it out from.
  final int? ms;

  /// Whether Perseus timed it. A time worked out from what is either side of a
  /// gap is shown, but never holds a best.
  final bool isTimed;

  bool get isCombined => last > first;
}

/// A lap's sectors in track order, covering all [count] of them.
///
/// [timed] is what Perseus has for the lap. The time through a gap is still
/// known: it runs from the end of the sector before it to the start of the one
/// after, or to the end of the lap.
List<SectorSpan> sectorSpans(
  Iterable<ApiLapSegment> timed, {
  required int count,
  required int? lapMs,
}) {
  final Map<int, ApiLapSegment> byIndex = <int, ApiLapSegment>{
    for (final ApiLapSegment s in timed) s.segmentIndex: s,
  };
  final List<SectorSpan> spans = <SectorSpan>[];
  int endMs = 0;
  for (int i = 0; i < count; i++) {
    if (byIndex[i] case final ApiLapSegment s) {
      spans.add(SectorSpan(first: i, last: i, ms: s.durationMs, isTimed: true));
      endMs = s.entryOffsetMs + s.durationMs;
      continue;
    }
    final int first = i;
    while (i + 1 < count && !byIndex.containsKey(i + 1)) {
      i++;
    }
    final int? until = i + 1 < count ? byIndex[i + 1]!.entryOffsetMs : lapMs;
    spans.add(
      SectorSpan(
        first: first,
        last: i,
        ms: until == null || until <= endMs ? null : until - endMs,
        isTimed: false,
      ),
    );
  }
  return spans;
}
