import 'dart:math' as math;

import '../../../core/units/geo_point.dart';
import '../../../services/database/stored_session.dart';
import 'lap_analysis.dart';
import 'playback_lap.dart';

/// Where the car was at any moment of a lap, for playback to draw.
///
/// A recording can hold several rows for each GPS fix, all repeating the last
/// place. Played as recorded, the car stands still and then jumps, once a
/// second on a 1 Hz receiver. This keeps only the rows with a fix of their
/// own and runs a smooth path through them, with no step in speed at a fix.
///
/// For display only. Lap times, sectors and every saved figure come from the
/// samples themselves.
class LapMotion {
  const LapMotion._({
    required this.elapsedS,
    required this.positions,
    required this.metres,
    required this.fixCount,
    required List<double> fixS,
    required List<double> fixM,
    required List<double> fixMps,
    required List<GeoPoint> fixes,
    required List<GeoPoint> directions,
  }) : _fixS = fixS,
       _fixM = fixM,
       _fixMps = fixMps,
       _fixes = fixes,
       _directions = directions;

  /// [samples] are one lap's, in order, and at least two.
  factory LapMotion.of(List<StoredSample> samples) =>
      LapMotion.ofRows(LapRows.alone(samples));

  /// A whole drive on the road, which stops at lights and junctions. The
  /// receiver wanders a little while the car stands still, and followed up
  /// close that turns the car on the spot, so a stop is held in one place.
  factory LapMotion.ofDrive(List<StoredSample> samples) {
    final LapRows rows = LapRows.alone(samples);
    return LapMotion._of(
      rows.rows,
      rows.seconds,
      rows.from,
      rows.to,
      holdsStops: true,
    );
  }

  /// A lap that may have run on from another, or into one. Its path is then
  /// the same over the line as theirs.
  factory LapMotion.ofRows(LapRows rows) =>
      LapMotion._of(rows.rows, rows.seconds, rows.from, rows.to);

  /// [elapsedS] counts from the row at [from], the lap's own first.
  factory LapMotion._of(
    List<StoredSample> samples,
    List<double> elapsedS,
    int from,
    int to, {
    bool holdsStops = false,
  }) {
    List<int> at = _fixesOf(samples, holdsStops: holdsStops);
    // Nothing to run a path through, so the rows are taken as they are.
    if (at.length < 2 && !holdsStops) {
      at = <int>[
        for (int i = 0; i < samples.length; i++)
          if (i == 0 || elapsedS[i] > elapsedS[i - 1]) i,
      ];
    }
    if (at.length < 2) at = <int>[0, samples.length - 1];

    final List<double> fixS = <double>[for (final int i in at) elapsedS[i]];
    final List<GeoPoint> fixes = <GeoPoint>[
      for (final int i in at) samples[i].position,
    ];
    final List<double> fixM = <double>[0];
    for (int i = 1; i < fixes.length; i++) {
      fixM.add(fixM.last + haversineBetween(fixes[i - 1], fixes[i]).metres);
    }
    final List<double> fixMps = _speeds(fixS, fixM);
    // Counted from the start of the lap, which is between fixes. Without one
    // from before it, the car is taken to have kept its speed.
    final double before = fixS.first >= 0
        ? _coasted(fixS.first, fixMps.first)
        : -_metresAt(0, fixS, fixM, fixMps);
    for (int i = 0; i < fixM.length; i++) {
      fixM[i] += before;
    }

    final LapMotion path = LapMotion._(
      elapsedS: elapsedS,
      positions: const <GeoPoint>[],
      metres: const <double>[],
      fixCount: at.where((int i) => i >= from && i <= to).length,
      fixS: fixS,
      fixM: fixM,
      fixMps: fixMps,
      fixes: fixes,
      directions: _directionsOf(fixes, fixM),
    );
    final List<double> metres = <double>[
      for (int i = from; i <= to; i++) path.metresAt(elapsedS[i]),
    ];
    return LapMotion._(
      elapsedS: elapsedS.sublist(from, to + 1),
      metres: metres,
      positions: <GeoPoint>[for (final double m in metres) path.pointAt(m)],
      fixCount: path.fixCount,
      fixS: fixS,
      fixM: fixM,
      fixMps: fixMps,
      fixes: fixes,
      directions: path._directions,
    );
  }

  /// Seconds since the lap began, one per sample.
  final List<double> elapsedS;

  /// Where the car was at each sample.
  final List<GeoPoint> positions;

  /// How far it had driven by each sample.
  final List<double> metres;

  /// How many places the receiver really gave.
  final int fixCount;

  final List<double> _fixS;
  final List<double> _fixM;
  final List<double> _fixMps;
  final List<GeoPoint> _fixes;

  /// Degrees moved per metre driven, at each fix.
  final List<GeoPoint> _directions;

  /// How far the car had driven [seconds] into the lap.
  double metresAt(double seconds) {
    final double at = _metresAt(seconds, _fixS, _fixM, _fixMps);
    return _fixS.first >= 0 ? math.max(0, at) : at;
  }

  /// How far either side of the lap its path is known, in metres.
  double get knownBeforeM => math.max(0, -_fixM.first);
  double get knownAfterM => math.max(0, _fixM.last - metres.last);

  static double _metresAt(
    double seconds,
    List<double> fixS,
    List<double> fixM,
    List<double> fixMps,
  ) {
    if (seconds <= fixS.first) {
      return fixM.first - _coasted(fixS.first - seconds, fixMps.first);
    }
    if (seconds >= fixS.last) {
      return fixM.last + _coasted(seconds - fixS.last, fixMps.last);
    }
    final (int i, double t) = LapAnalysis.bracketFor(fixS, seconds);
    return _hermite(
      fixM[i],
      fixM[i + 1],
      fixMps[i],
      fixMps[i + 1],
      fixS[i + 1] - fixS[i],
      t,
    );
  }

  /// Where the car was [atM] metres into the lap.
  GeoPoint pointAt(double atM) {
    if (atM <= _fixM.first) {
      return _along(_fixes.first, _directions.first, atM - _fixM.first);
    }
    if (atM >= _fixM.last) {
      return _along(_fixes.last, _directions.last, atM - _fixM.last);
    }
    final (int i, double t) = LapAnalysis.bracketFor(_fixM, atM);
    final GeoPoint a = _fixes[i];
    final GeoPoint b = _fixes[i + 1];
    final double span = _fixM[i + 1] - _fixM[i];
    // Nobody knows which way it went, so the line does not make up a bend.
    if (span > _longestBendM) return GeoPoint.lerp(a, b, t);
    final GeoPoint from = _directions[i];
    final GeoPoint to = _directions[i + 1];
    return GeoPoint(
      latitude: _hermite(
        a.latitude,
        b.latitude,
        from.latitude,
        to.latitude,
        span,
        t,
      ),
      longitude: _hermite(
        a.longitude,
        b.longitude,
        from.longitude,
        to.longitude,
        span,
        t,
      ),
    );
  }

  /// Fixes further apart than this are a dropout rather than a corner.
  static const double _longestBendM = 100;

  /// The longest the car is moved on past its last fix.
  static const double _longestCoastS = 1.5;

  /// Below this the car may really have been in one place for two fixes.
  static const double _stoppedMph = 3;

  /// How far a stopped car's place may drift and still be the same stop.
  static const double _wanderM = 5;

  static double _coasted(double seconds, double mps) =>
      math.min(seconds, _longestCoastS) * mps;

  static GeoPoint _along(GeoPoint from, GeoPoint direction, double metres) =>
      GeoPoint(
        latitude: from.latitude + direction.latitude * metres,
        longitude: from.longitude + direction.longitude * metres,
      );

  /// The rows that carry a place of their own.
  ///
  /// Not every file flags them, and some flag every row, so a place repeated
  /// at speed counts as the receiver having nothing new to say.
  static List<int> _fixesOf(
    List<StoredSample> samples, {
    required bool holdsStops,
  }) {
    final bool flagged = samples.any((StoredSample s) => s.gpsUpdate);
    final bool hasSpeed = samples.any(
      (StoredSample s) => s.speedMph >= _stoppedMph,
    );
    final List<int> at = <int>[];
    bool heldFirst = false;
    for (int i = 0; i < samples.length; i++) {
      final StoredSample s = samples[i];
      if (flagged && !s.gpsUpdate) continue;
      if (at.isNotEmpty) {
        final StoredSample last = samples[at.last];
        if (s.elapsedS <= last.elapsedS) continue;
        if (s.lat == last.lat &&
            s.lng == last.lng &&
            (!hasSpeed || s.speedMph >= _stoppedMph)) {
          heldFirst = heldFirst || at.length == 1;
          continue;
        }
        if (holdsStops &&
            hasSpeed &&
            s.speedMph < _stoppedMph &&
            haversineBetween(last.position, s.position).metres < _wanderM) {
          continue;
        }
      }
      at.add(i);
    }
    // The lap opened on a place held over from before it, so when the car was
    // there is not known.
    if (heldFirst && at.length > 2) at.removeAt(0);
    return at;
  }

  /// The speed at each fix, chosen so the distance between two never
  /// overshoots or runs backwards (Fritsch and Butland's monotone cubic).
  static List<double> _speeds(List<double> seconds, List<double> metres) {
    double between(int i) {
      final double s = seconds[i + 1] - seconds[i];
      return s <= 0 ? 0 : (metres[i + 1] - metres[i]) / s;
    }

    final int last = metres.length - 1;
    return <double>[
      for (int i = 0; i <= last; i++)
        if (i == 0)
          between(0)
        else if (i == last)
          between(last - 1)
        else
          _blend(
            between(i - 1),
            between(i),
            seconds[i] - seconds[i - 1],
            seconds[i + 1] - seconds[i],
          ),
    ];
  }

  static double _blend(double before, double after, double h0, double h1) {
    if (before <= 0 || after <= 0) return 0;
    final double w0 = 2 * h1 + h0;
    final double w1 = h1 + 2 * h0;
    return (w0 + w1) / (w0 / before + w1 / after);
  }

  /// Which way the line runs at each fix: that of the circle through it and
  /// the fixes either side.
  static List<GeoPoint> _directionsOf(
    List<GeoPoint> fixes,
    List<double> metres,
  ) {
    GeoPoint between(int i) {
      final double m = metres[i + 1] - metres[i];
      if (m <= 0) return const GeoPoint(latitude: 0, longitude: 0);
      return GeoPoint(
        latitude: (fixes[i + 1].latitude - fixes[i].latitude) / m,
        longitude: (fixes[i + 1].longitude - fixes[i].longitude) / m,
      );
    }

    final int last = fixes.length - 1;
    return <GeoPoint>[
      for (int i = 0; i <= last; i++)
        if (i == 0)
          between(0)
        else if (i == last)
          between(last - 1)
        else if (metres[i + 1] - metres[i - 1] case final double both
            when both > 0)
          // Weighted to the nearer side.
          GeoPoint.lerp(
            between(i - 1),
            between(i),
            (metres[i] - metres[i - 1]) / both,
          )
        else
          between(i),
    ];
  }

  /// From [a] to [b] over [span], leaving at slope [from] and arriving at
  /// slope [to].
  static double _hermite(
    double a,
    double b,
    double from,
    double to,
    double span,
    double t,
  ) {
    final double t2 = t * t;
    final double t3 = t2 * t;
    return a +
        (b - a) * (3 * t2 - 2 * t3) +
        span * (from * (t3 - 2 * t2 + t) + to * (t3 - t2));
  }
}
