import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import 'driving_line.dart';
import 'lap_trace.dart';
import 'sector_spans.dart';
import 'session_turns.dart';

/// One sector of the track, and the quickest clean pass through it.
@immutable
class BestSector {
  const BestSector({
    required this.index,
    required this.bestMs,
    required this.lapNumber,
    this.startM,
    this.endM,
  });

  final int index;
  final int bestMs;

  /// The lap that drove it.
  final int lapNumber;

  /// Metres along the driving line. Null when no lap could be placed on it.
  final double? startM;
  final double? endM;

  int get number => index + 1;
}

/// How far behind the best sectors a lap had fallen [atM] metres in.
typedef LossPoint = ({double atM, double lostMs});

/// Every lap of a session against its best sectors.
///
/// The sectors are Perseus' own, so what each lap lost adds up to its time
/// less the optimal lap.
@immutable
class SessionTimeLost {
  const SessionTimeLost({
    required this.laps,
    required this.sectors,
    required this.line,
    required this.traces,
    required Map<(int, int), int> times,
    required Map<int, List<SectorSpan>> spans,
  }) : _times = times,
       _spans = spans;

  /// Null on a layout with no sectors, or before a clean lap has driven each.
  static SessionTimeLost? of({
    required List<StoredLap> laps,
    required ApiSessionSegments segments,
    DrivingLine? line,
    Map<int, LapTrace> traces = const <int, LapTrace>{},
  }) {
    final List<StoredLap> raced = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.isRaced) lap,
    ];
    final Set<int> clean = <int>{
      for (final StoredLap lap in raced)
        if (lap.quality.isClean) lap.lapNumber,
    };
    if (segments.segmentCount == 0) return null;

    /// Where sector [index] begins: the middle of where the laps were when
    /// Perseus had each of them enter it.
    double? startOf(int index) {
      if (line == null) return null;
      if (index == 0) return 0;
      if (index == segments.segmentCount) return line.lengthM;
      final List<double> places = <double>[
        for (final ApiLapSegment s in segments.segments)
          if (s.segmentIndex == index)
            if (traces[s.lapNumber] case final LapTrace trace)
              trace.metresAt(s.entryOffsetMs.toDouble()),
      ];
      return places.isEmpty ? null : median(places);
    }

    final List<BestSector> sectors = <BestSector>[];
    for (int i = 0; i < segments.segmentCount; i++) {
      ApiLapSegment? best;
      for (final ApiLapSegment s in segments.segments) {
        if (s.segmentIndex != i || !clean.contains(s.lapNumber)) continue;
        if (best == null || s.durationMs < best.durationMs) best = s;
      }
      if (best == null) return null;
      sectors.add(
        BestSector(
          index: i,
          bestMs: best.durationMs,
          lapNumber: best.lapNumber,
          startM: startOf(i),
          endM: startOf(i + 1),
        ),
      );
    }
    final Map<int, List<ApiLapSegment>> byLap = segments.byLap;
    return SessionTimeLost(
      laps: raced,
      sectors: sectors,
      line: line,
      traces: traces,
      times: <(int, int), int>{
        for (final ApiLapSegment s in segments.segments)
          (s.lapNumber, s.segmentIndex): s.durationMs,
      },
      spans: <int, List<SectorSpan>>{
        for (final StoredLap lap in raced)
          lap.lapNumber: sectorSpans(
            byLap[lap.lapNumber] ?? const <ApiLapSegment>[],
            count: segments.segmentCount,
            lapMs: lap.durationMs,
          ),
      },
    );
  }

  /// Every raced lap, whether or not it counts.
  final List<StoredLap> laps;
  final List<BestSector> sectors;

  /// Null when the layout is not on this phone. The figures stand without it.
  final DrivingLine? line;

  /// Each lap laid along [line], by lap number.
  final Map<int, LapTrace> traces;

  /// Milliseconds by lap number and sector index.
  final Map<(int, int), int> _times;

  final Map<int, List<SectorSpan>> _spans;

  /// The best sectors put together.
  int get optimalMs =>
      sectors.fold(0, (int sum, BestSector s) => sum + s.bestMs);

  /// How long [lapNumber] took through [sector]. Null when it was not timed
  /// there.
  int? sectorMs(int lapNumber, BestSector sector) =>
      _times[(lapNumber, sector.index)];

  /// [lap]'s sectors, with those either side of a GPS dropout as one.
  List<SectorSpan> spansOf(StoredLap lap) => _spans[lap.lapNumber]!;

  /// The best times through [span]'s sectors, added up.
  int bestMsOf(SectorSpan span) => sectors
      .getRange(span.first, span.last + 1)
      .fold(0, (int sum, BestSector s) => sum + s.bestMs);

  /// What a lap lost altogether.
  int lostMs(StoredLap lap) => lap.durationMs! - optimalMs;

  /// How the loss built up round [lapNumber], from the start line to the
  /// finish. It passes through each sector's own loss at its boundary.
  ///
  /// Null when the lap was not timed in every sector, or a sector could not
  /// be placed on the track.
  List<LossPoint>? curveOf(int lapNumber) {
    final List<LossPoint> curve = <LossPoint>[(atM: 0, lostMs: 0)];
    double lost = 0;
    for (final BestSector sector in sectors) {
      final int? ms = sectorMs(lapNumber, sector);
      final double? from = sector.startM;
      final double? to = sector.endM;
      if (ms == null || from == null || to == null || to <= from) return null;
      final double loss = (ms - sector.bestMs).toDouble();

      /// How far behind the best pass the lap is, since the sector began.
      double? behindAt(double atM) {
        final double? own = traces[lapNumber]?.msBetween(from, atM);
        final double? best = traces[sector.lapNumber]?.msBetween(from, atM);
        return own == null || best == null ? null : own - best;
      }

      // Perseus times the boundaries itself, a few hundredths from here.
      // Spreading that over the sector keeps the curve on its figures.
      final double? end = behindAt(to);
      if (end != null) {
        for (double at = from + _stepM; at < to - _stepM / 2; at += _stepM) {
          if (behindAt(at) case final double behind) {
            curve.add((
              atM: at,
              lostMs: lost + behind + (loss - end) * (at - from) / (to - from),
            ));
          }
        }
      }
      lost += loss;
      curve.add((atM: to, lostMs: lost));
    }
    return curve;
  }

  static const double _stepM = 10;
}
