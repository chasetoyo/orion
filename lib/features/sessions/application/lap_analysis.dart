import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';

/// Derived lap and sector analysis — sector times, distance-normalised
/// mini-sectors, the optimal lap, best/worst.
///
/// Pure functions, no Riverpod: directly testable, and the provider layer
/// stays a wiring concern, same pattern as `track_listing.dart`. Nothing in
/// this file touches colour or `AppPalette` — that's a presentation-layer
/// decision (Phase 11) made from the durations computed here.
///
/// **Why this exists at all:** `sector_times_ms` is in the API schema and is
/// selected by Perseus' repository, but nothing server-side ever writes it —
/// it is always null. The track config's `split_lines` geometry and the
/// session's own samples are what's actually available, so sectors are
/// derived here instead.
///
/// One mini-sector, distance-normalised. Used for racing-line colouring: a
/// lap is compared to the driver's own best through the same mini-sector, not
/// against a fixed clock, so a slow corner and a fast straight are each
/// judged against themselves.
@immutable
class MiniSector {
  const MiniSector({required this.index, required this.duration});

  final int index;
  final LapTime duration;
}

/// The fastest and slowest completed racing laps, or both null when there
/// aren't any yet.
typedef BestAndWorstLap = ({StoredLap? best, StoredLap? worst});

abstract final class LapAnalysis {
  /// How many mini-sectors a lap is split into for colouring. Fixed rather
  /// than configurable: comparing two laps' mini-sector arrays only makes
  /// sense when they were divided the same way.
  static const int miniSectorDivisions = 20;

  /// The out-lap and any unclosed lap are excluded — matching how the
  /// backend's own summary scoring treats `lap_number == 0`. Both null when
  /// there are no completed racing laps.
  static BestAndWorstLap bestAndWorstLap(List<StoredLap> laps) {
    final List<StoredLap> racing = <StoredLap>[
      for (final StoredLap lap in laps)
        if (!lap.isOutLap && lap.isClosed) lap,
    ];
    if (racing.isEmpty) return (best: null, worst: null);

    StoredLap best = racing.first;
    StoredLap worst = racing.first;
    for (final StoredLap lap in racing.skip(1)) {
      if (lap.durationMs! < best.durationMs!) best = lap;
      if (lap.durationMs! > worst.durationMs!) worst = lap;
    }
    return (best: best, worst: worst);
  }

  /// Splits one lap's samples into [miniSectorDivisions] equal-distance
  /// pieces, each holding how long that piece took.
  ///
  /// Fewer than two samples describes nothing — an empty list, not a guess.
  static List<MiniSector> miniSectorsFor(List<StoredSample> samples) {
    if (samples.length < 2) return const <MiniSector>[];
    final List<double> boundaries = _distanceBoundaryTimes(
      samples,
      miniSectorDivisions,
    );
    final List<LapTime> durations = _durationsBetween(boundaries);
    return <MiniSector>[
      for (int i = 0; i < durations.length; i++)
        MiniSector(index: i, duration: durations[i]),
    ];
  }

  /// The fastest duration recorded through each mini-sector index, across
  /// every lap supplied. The reference a single lap's line is coloured
  /// against — green where it beat this, red where it didn't.
  ///
  /// Laps with mismatched mini-sector counts (shouldn't happen — divisions is
  /// fixed — but a lap too short to divide comes back empty) are skipped
  /// rather than corrupting the comparison.
  static List<LapTime> bestMiniSectorTimes(
    List<List<MiniSector>> miniSectorsPerLap,
  ) {
    final List<List<MiniSector>> comparable = <List<MiniSector>>[
      for (final List<MiniSector> sectors in miniSectorsPerLap)
        if (sectors.length == miniSectorDivisions) sectors,
    ];
    if (comparable.isEmpty) return const <LapTime>[];

    return <LapTime>[
      for (int i = 0; i < miniSectorDivisions; i++)
        comparable
            .map((List<MiniSector> sectors) => sectors[i].duration)
            .reduce(
              (LapTime a, LapTime b) =>
                  a.milliseconds <= b.milliseconds ? a : b,
            ),
    ];
  }

  /// Sector durations for one lap, derived from the track config's
  /// [splitLines]. Falls back to three equal-distance thirds when the config
  /// has none, or when a line's crossing can't be found in this lap's
  /// samples — a missed split (a GPS dropout, a line that doesn't intersect
  /// the recorded path) is still a completed lap, and the fallback keeps its
  /// row populated rather than blank.
  static List<LapTime> sectorTimesFor({
    required List<StoredSample> samples,
    required List<GeoSegment> splitLines,
  }) {
    if (samples.length < 2) return const <LapTime>[];
    return _durationsBetween(_sectorBoundaries(samples, splitLines));
  }

  /// The theoretical fastest lap: the sum of the quickest recorded time
  /// through each sector, even if no single lap strung all of them together.
  ///
  /// Meaningful only with two or more laps that agree on sector count —
  /// otherwise the sum isn't comparing like with like, and with a single lap
  /// it would just equal that lap's own time, which isn't worth a row of its
  /// own.
  static LapTime? optimalLap(List<List<LapTime>> sectorTimesPerLap) {
    final List<List<LapTime>> comparable = <List<LapTime>>[
      for (final List<LapTime> times in sectorTimesPerLap)
        if (times.isNotEmpty) times,
    ];
    if (comparable.length < 2) return null;

    final int sectorCount = comparable.first.length;
    if (comparable.any((List<LapTime> times) => times.length != sectorCount)) {
      return null;
    }

    int totalMs = 0;
    for (int s = 0; s < sectorCount; s++) {
      int best = comparable.first[s].milliseconds;
      for (final List<LapTime> times in comparable.skip(1)) {
        if (times[s].milliseconds < best) best = times[s].milliseconds;
      }
      totalMs += best;
    }
    return LapTime.fromMilliseconds(totalMs);
  }

  static List<double> _sectorBoundaries(
    List<StoredSample> samples,
    List<GeoSegment> splitLines,
  ) {
    if (splitLines.isNotEmpty) {
      final List<double> crossings = <double>[
        for (final GeoSegment line in splitLines)
          if (_crossingTime(samples, line) case final double t) t,
      ]..sort();
      // Every line has to be found, or the crossing set doesn't actually
      // describe this lap — falling through beats reporting a sector time
      // that skipped a missed split.
      if (crossings.length == splitLines.length) {
        return <double>[
          samples.first.elapsedS,
          ...crossings,
          samples.last.elapsedS,
        ];
      }
    }
    return _distanceBoundaryTimes(samples, 3);
  }

  /// The elapsed time of the first point where consecutive samples cross
  /// [line], interpolated between the two straddling samples. Null if the lap
  /// never crosses it.
  static double? _crossingTime(List<StoredSample> samples, GeoSegment line) {
    for (int i = 0; i < samples.length - 1; i++) {
      final StoredSample s1 = samples[i];
      final StoredSample s2 = samples[i + 1];
      final double? t = _segmentIntersectionFraction(
        a: s1.position,
        b: s2.position,
        c: line.a,
        d: line.b,
      );
      if (t != null) {
        return s1.elapsedS + (s2.elapsedS - s1.elapsedS) * t;
      }
    }
    return null;
  }

  /// Standard 2D segment-segment intersection, treating lat/lng as flat
  /// coordinates — the same assumption the track layout painter makes, and
  /// just as valid here: this only needs to detect a topological crossing at
  /// track scale, not measure a distance.
  ///
  /// Returns the fraction along `a→b` where the segments cross, or null if
  /// they're parallel or don't cross within both segments' bounds.
  static double? _segmentIntersectionFraction({
    required GeoPoint a,
    required GeoPoint b,
    required GeoPoint c,
    required GeoPoint d,
  }) {
    final double x1 = a.longitude, y1 = a.latitude;
    final double x2 = b.longitude, y2 = b.latitude;
    final double x3 = c.longitude, y3 = c.latitude;
    final double x4 = d.longitude, y4 = d.latitude;

    final double denominator = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4);
    if (denominator.abs() < 1e-12) return null;

    final double t =
        ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / denominator;
    final double u =
        ((x1 - x3) * (y1 - y2) - (y1 - y3) * (x1 - x2)) / denominator;

    if (t < 0 || t > 1 || u < 0 || u > 1) return null;
    return t;
  }

  /// Elapsed time at each of `divisions + 1` equal fractions of cumulative
  /// distance along [samples], from the lap start to the lap end inclusive.
  ///
  /// Distance, not time, is what's divided evenly: a slow corner still gets a
  /// boundary at whatever share of the lap's length it actually occupies, so
  /// two laps with different lines through the same section stay comparable
  /// at each boundary rather than being sliced by a clock that ran at
  /// different speeds for each of them.
  static List<double> _distanceBoundaryTimes(
    List<StoredSample> samples,
    int divisions,
  ) {
    final List<double> cumulative = <double>[0];
    for (int i = 1; i < samples.length; i++) {
      cumulative.add(
        cumulative.last +
            haversineBetween(samples[i - 1].position, samples[i].position)
                .metres,
      );
    }
    final double total = cumulative.last;

    // A lap that never moved (GPS stuck, or a rolling start with no motion
    // yet) has no distance to divide — every boundary collapses to the start
    // rather than dividing by zero.
    if (total <= 0) {
      return <double>[
        for (int d = 0; d <= divisions; d++) samples.first.elapsedS,
      ];
    }

    return <double>[
      for (int d = 0; d <= divisions; d++)
        _timeAtDistanceFraction(samples, cumulative, total * d / divisions),
    ];
  }

  static double _timeAtDistanceFraction(
    List<StoredSample> samples,
    List<double> cumulative,
    double targetDistance,
  ) {
    for (int i = 1; i < cumulative.length; i++) {
      if (cumulative[i] >= targetDistance) {
        final double segmentDistance = cumulative[i] - cumulative[i - 1];
        final double fraction = segmentDistance <= 0
            ? 0
            : (targetDistance - cumulative[i - 1]) / segmentDistance;
        final double t1 = samples[i - 1].elapsedS;
        final double t2 = samples[i].elapsedS;
        return t1 + (t2 - t1) * fraction;
      }
    }
    return samples.last.elapsedS;
  }

  static List<LapTime> _durationsBetween(List<double> boundaries) => <LapTime>[
    for (int i = 0; i < boundaries.length - 1; i++)
      LapTime.fromMilliseconds(
        ((boundaries[i + 1] - boundaries[i]) * 1000).round(),
      ),
  ];
}
