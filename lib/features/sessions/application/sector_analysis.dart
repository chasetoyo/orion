import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';
import 'lap_analysis.dart';

/// Per-sector coaching: what each sector cost, which part of it leaked the
/// time, and the one thing worth changing.
///
/// **The time delta is the truth; the score is a reading of it.** Every
/// factor's score is derived from a measured time difference against a
/// reference, never from an absolute target — there is no "good" cornering
/// speed in the abstract, only faster or slower than a lap that actually
/// happened. That rules out the shape of the server's session scores, which
/// divide by fixed constants (85 mph, 0.30 G) and so say more about the car
/// than the driver.
///
/// Everything here is measured from GPS and the phone's accelerometers, plus
/// OBD when an adapter was paired. **Brake application is inferred from
/// longitudinal G, not read from a brake sensor**, and steering angle, brake
/// pressure and gear are not available at all — they need a CAN bus rather
/// than the OBD-II port. Nothing in this file may claim to know them.

/// Which third of a sector a measurement belongs to.
///
/// Equal thirds by distance, matching how [LapAnalysis] divides everything
/// else: a slow corner still gets the share of the sector its length actually
/// occupies, so two laps stay comparable at each boundary rather than being
/// sliced by a clock that ran at different speeds for each of them.
enum SectorPhase { braking, cornering, exit }

/// One thing a driver can change, scored per sector.
///
/// The first three carry a time attribution — their phase deltas sum exactly
/// to the sector delta, because they *are* the sector split. [consistency] and
/// [line] describe the same sector from a different angle and deliberately
/// carry no delta of their own; adding them to the others would double-count
/// the time.
enum SectorFactor { braking, cornering, exit, consistency, line }

/// Everything one lap's pass through one sector can be measured for.
@immutable
class SectorPass {
  const SectorPass({
    required this.index,
    required this.lapNumber,
    required this.duration,
    required this.phases,
    required this.entrySpeedMph,
    required this.minSpeedMph,
    required this.exitSpeedMph,
    required this.peakLateralG,
    required this.peakDecelG,
    required this.path,
  });

  final int index;
  final int lapNumber;
  final LapTime duration;

  /// One duration per [SectorPhase], in order. Always three entries.
  final List<LapTime> phases;

  final double entrySpeedMph;

  /// The slowest point in the sector — the corner, on any sector that has one.
  final double minSpeedMph;

  final double exitSpeedMph;

  /// Strongest cornering load recorded in the sector.
  final double peakLateralG;

  /// Strongest deceleration, as a positive number. Inferred from longitudinal
  /// G, so it includes engine braking and downhill sections, not just the
  /// brake pedal.
  final double peakDecelG;

  /// The line taken, for comparison against the reference's path.
  final List<GeoPoint> path;

  LapTime phase(SectorPhase which) => phases[which.index];
}

/// One factor's verdict for one sector.
@immutable
class SectorFactorScore {
  const SectorFactorScore({
    required this.factor,
    required this.score,
    required this.deltaMs,
    required this.hasDelta,
    required this.yours,
    required this.reference,
  });

  final SectorFactor factor;

  /// 0–10. Ten means matched or beat the reference.
  final double score;

  /// Signed milliseconds against the reference, positive meaning slower.
  /// Meaningless unless [hasDelta].
  final int deltaMs;

  /// Whether this factor owns a share of the sector's time. False for
  /// [SectorFactor.consistency] and [SectorFactor.line].
  final bool hasDelta;

  /// The measurement behind the score, and the reference's own — the pair a
  /// screen shows to explain *why*. Units depend on the factor: mph for
  /// cornering and exit, G for braking, a percentage for consistency, metres
  /// for line.
  final double yours;
  final double reference;
}

/// One sector, scored.
@immutable
class SectorVerdict {
  const SectorVerdict({
    required this.index,
    required this.duration,
    required this.referenceDuration,
    required this.factors,
  });

  final int index;
  final LapTime duration;
  final LapTime referenceDuration;

  final List<SectorFactorScore> factors;

  int get deltaMs => duration.differenceTo(referenceDuration);

  /// The mean of the factor scores — a sector-level headline, not a separate
  /// measurement.
  double get score {
    if (factors.isEmpty) return 0;
    double total = 0;
    for (final SectorFactorScore factor in factors) {
      total += factor.score;
    }
    return total / factors.length;
  }

  /// The one thing worth changing here: the weakest factor that actually
  /// costs time, falling back to the weakest overall when the sector is
  /// already at or under the reference.
  ///
  /// Null only when nothing could be scored at all.
  SectorFactorScore? get weakest {
    final List<SectorFactorScore> costing = <SectorFactorScore>[
      for (final SectorFactorScore factor in factors)
        if (factor.hasDelta && factor.deltaMs > 0) factor,
    ];
    final List<SectorFactorScore> pool = costing.isNotEmpty ? costing : factors;
    if (pool.isEmpty) return null;
    return pool.reduce(
      (SectorFactorScore a, SectorFactorScore b) => a.score <= b.score ? a : b,
    );
  }
}

/// A whole session, sector by sector.
@immutable
class SessionAnalysis {
  const SessionAnalysis({
    required this.sectors,
    required this.lapNumber,
    required this.referenceLapNumber,
    required this.isDerivedSectors,
    this.lapNumbers = const <int>[],
  });

  /// Ordered by sector index.
  final List<SectorVerdict> sectors;

  /// Every racing lap that could be measured, ascending — what the reference
  /// picker can offer.
  final List<int> lapNumbers;

  /// The lap being analysed — the session's best, unless one was chosen.
  final int lapNumber;

  /// Null when each sector is measured against the best pass through *that*
  /// sector rather than against one lap: the theoretical best, which no
  /// single lap may have strung together.
  final int? referenceLapNumber;

  /// Whether the sectors came from the track's split lines or from an equal
  /// three-way division. A derived sector is a third of the lap, not a timing
  /// sector, and must not be labelled as one.
  final bool isDerivedSectors;

  /// Total time against the reference across every sector.
  int get deltaMs {
    int total = 0;
    for (final SectorVerdict sector in sectors) {
      total += sector.deltaMs;
    }
    return total;
  }

  /// The sector costing the most time, or null when nothing is behind.
  SectorVerdict? get worstSector {
    SectorVerdict? worst;
    for (final SectorVerdict sector in sectors) {
      if (sector.deltaMs <= 0) continue;
      if (worst == null || sector.deltaMs > worst.deltaMs) worst = sector;
    }
    return worst;
  }
}

abstract final class SectorAnalysis {
  /// How much slower than the reference a phase must be to score zero, as a
  /// fraction of the reference's own time through it.
  ///
  /// Ten percent. A phase that takes a tenth longer than the reference is not
  /// a rough edge, it is a different corner — and scoring anything worse than
  /// that on the same scale would compress every ordinary lap into the top of
  /// the range where nothing is distinguishable.
  static const double phaseZeroBand = 0.10;

  /// Where sector-time spread stops scoring. Five percent, not the ten the
  /// server's lap-level consistency score uses: a sector is a fraction of a
  /// lap, so the same absolute wobble is a larger share of it.
  static const double consistencyZeroBand = 0.05;

  /// How far off the reference's line scores zero, in metres. Three metres is
  /// most of a car's width — beyond that it is a different line, not a loose
  /// one. GPS noise alone runs under a metre with a clear sky.
  static const double lineZeroMetres = 3.0;

  /// Below this deceleration a sample doesn't count as braking. Coasting and
  /// a slight downhill both sit under it.
  static const double brakingThresholdG = 0.15;

  /// Splits one lap into sectors and measures each.
  ///
  /// Empty when the lap is too short to divide. [splitLines] comes from the
  /// track config; an empty list yields the same equal thirds
  /// [LapAnalysis.sectorTimesFor] falls back to.
  static List<SectorPass> measureLap({
    required List<StoredSample> samples,
    required List<GeoSegment> splitLines,
    required int lapNumber,
  }) {
    if (samples.length < 2) return const <SectorPass>[];

    final List<LapTime> sectorTimes = LapAnalysis.sectorTimesFor(
      samples: samples,
      splitLines: splitLines,
    );
    if (sectorTimes.isEmpty) return const <SectorPass>[];

    // Re-derive the boundaries as sample ranges. sectorTimesFor gives
    // durations; measuring needs the samples themselves.
    final List<int> bounds = _sectorSampleBounds(
      samples,
      splitLines,
      sectorTimes.length,
    );

    return <SectorPass>[
      for (int i = 0; i < sectorTimes.length; i++)
        if (_measure(
              samples.sublist(bounds[i], bounds[i + 1] + 1),
              index: i,
              lapNumber: lapNumber,
              duration: sectorTimes[i],
            )
            case final SectorPass pass)
          pass,
    ];
  }

  /// The best recorded pass through each sector index, across every lap.
  ///
  /// The theoretical best: sector 1 may come from lap 3 and sector 2 from lap
  /// 7. That is the honest target — every one of these times has actually
  /// been driven, just never in the same lap.
  static List<SectorPass> bestPassPerSector(List<List<SectorPass>> perLap) {
    final Map<int, SectorPass> best = <int, SectorPass>{};
    for (final List<SectorPass> lap in perLap) {
      for (final SectorPass pass in lap) {
        final SectorPass? current = best[pass.index];
        if (current == null ||
            pass.duration.milliseconds < current.duration.milliseconds) {
          best[pass.index] = pass;
        }
      }
    }
    final List<int> indices = best.keys.toList()..sort();
    return <SectorPass>[for (final int index in indices) best[index]!];
  }

  /// Scores one lap's sectors against [reference], sector index by sector
  /// index.
  ///
  /// [allLaps] supplies the spread that the consistency factor reads; pass
  /// every racing lap's passes, including [lap]'s own.
  static List<SectorVerdict> score({
    required List<SectorPass> lap,
    required List<SectorPass> reference,
    required List<List<SectorPass>> allLaps,
  }) {
    final Map<int, SectorPass> referenceByIndex = <int, SectorPass>{
      for (final SectorPass pass in reference) pass.index: pass,
    };

    return <SectorVerdict>[
      for (final SectorPass pass in lap)
        if (referenceByIndex[pass.index] case final SectorPass against)
          SectorVerdict(
            index: pass.index,
            duration: pass.duration,
            referenceDuration: against.duration,
            factors: _factorsFor(pass, against, allLaps),
          ),
    ];
  }

  static List<SectorFactorScore> _factorsFor(
    SectorPass pass,
    SectorPass reference,
    List<List<SectorPass>> allLaps,
  ) {
    return <SectorFactorScore>[
      _phaseScore(
        SectorFactor.braking,
        SectorPhase.braking,
        pass,
        reference,
        yours: pass.peakDecelG,
        theirs: reference.peakDecelG,
      ),
      _phaseScore(
        SectorFactor.cornering,
        SectorPhase.cornering,
        pass,
        reference,
        yours: pass.minSpeedMph,
        theirs: reference.minSpeedMph,
      ),
      _phaseScore(
        SectorFactor.exit,
        SectorPhase.exit,
        pass,
        reference,
        yours: pass.exitSpeedMph,
        theirs: reference.exitSpeedMph,
      ),
      _consistencyScore(pass.index, allLaps),
      _lineScore(pass, reference),
    ];
  }

  static SectorFactorScore _phaseScore(
    SectorFactor factor,
    SectorPhase phase,
    SectorPass pass,
    SectorPass reference, {
    required double yours,
    required double theirs,
  }) {
    final int deltaMs = pass.phase(phase).differenceTo(reference.phase(phase));
    final int referenceMs = reference.phase(phase).milliseconds;
    // A zero-length reference phase can't be divided into; it also can't have
    // been beaten, so a matching phase reads as full marks rather than as a
    // failure.
    final double band = referenceMs * phaseZeroBand;
    final double score = band <= 0
        ? (deltaMs <= 0 ? 10 : 0)
        : (10 * (1 - deltaMs / band)).clamp(0, 10).toDouble();

    return SectorFactorScore(
      factor: factor,
      score: score,
      deltaMs: deltaMs,
      hasDelta: true,
      yours: yours,
      reference: theirs,
    );
  }

  /// Spread of this sector's times across the session, as a coefficient of
  /// variation.
  ///
  /// Its [SectorFactorScore.yours] is that spread as a percentage, and its
  /// reference is zero — the only spread worth aiming at.
  static SectorFactorScore _consistencyScore(
    int index,
    List<List<SectorPass>> allLaps,
  ) {
    final List<int> times = <int>[
      for (final List<SectorPass> lap in allLaps)
        for (final SectorPass pass in lap)
          if (pass.index == index) pass.duration.milliseconds,
    ];

    // One lap is perfectly consistent with itself, which says nothing. Five,
    // the same neutral the server uses when it cannot tell.
    if (times.length < 2) {
      return const SectorFactorScore(
        factor: SectorFactor.consistency,
        score: 5,
        deltaMs: 0,
        hasDelta: false,
        yours: 0,
        reference: 0,
      );
    }

    final double mean = times.reduce((int a, int b) => a + b) / times.length;
    if (mean <= 0) {
      return const SectorFactorScore(
        factor: SectorFactor.consistency,
        score: 5,
        deltaMs: 0,
        hasDelta: false,
        yours: 0,
        reference: 0,
      );
    }

    double variance = 0;
    for (final int time in times) {
      variance += (time - mean) * (time - mean);
    }
    final double cv = math.sqrt(variance / times.length) / mean;

    return SectorFactorScore(
      factor: SectorFactor.consistency,
      score: (10 * (1 - cv / consistencyZeroBand)).clamp(0, 10).toDouble(),
      deltaMs: 0,
      hasDelta: false,
      yours: cv * 100,
      reference: 0,
    );
  }

  /// How far the line ran from the reference's, in metres.
  ///
  /// Each of this pass's points is measured to the nearest point on the
  /// reference's path, which is direction-agnostic and tolerant of the two
  /// laps being sampled at different rates — the alternative, pairing points
  /// by index, would report a gap whenever one lap simply logged more of them.
  static SectorFactorScore _lineScore(SectorPass pass, SectorPass reference) {
    if (pass.path.isEmpty || reference.path.isEmpty) {
      return const SectorFactorScore(
        factor: SectorFactor.line,
        score: 5,
        deltaMs: 0,
        hasDelta: false,
        yours: 0,
        reference: 0,
      );
    }

    double total = 0;
    for (final GeoPoint point in pass.path) {
      double nearest = double.infinity;
      for (final GeoPoint other in reference.path) {
        final double metres = haversineBetween(point, other).metres;
        if (metres < nearest) nearest = metres;
      }
      total += nearest;
    }
    final double mean = total / pass.path.length;

    return SectorFactorScore(
      factor: SectorFactor.line,
      score: (10 * (1 - mean / lineZeroMetres)).clamp(0, 10).toDouble(),
      deltaMs: 0,
      hasDelta: false,
      yours: mean,
      reference: 0,
    );
  }

  static SectorPass? _measure(
    List<StoredSample> samples, {
    required int index,
    required int lapNumber,
    required LapTime duration,
  }) {
    if (samples.length < 2) return null;

    double minSpeed = samples.first.speedMph;
    double peakLateral = 0;
    double peakDecel = 0;
    for (final StoredSample sample in samples) {
      if (sample.speedMph < minSpeed) minSpeed = sample.speedMph;
      final double lateral = sample.accelY.abs();
      if (lateral > peakLateral) peakLateral = lateral;
      // Negative longitudinal G is deceleration; reported positive so a bigger
      // number always means more of the thing named.
      final double decel = -sample.accelX;
      if (decel > peakDecel) peakDecel = decel;
    }

    return SectorPass(
      index: index,
      lapNumber: lapNumber,
      duration: duration,
      phases: _phaseDurations(samples),
      entrySpeedMph: samples.first.speedMph,
      minSpeedMph: minSpeed,
      exitSpeedMph: samples.last.speedMph,
      peakLateralG: peakLateral,
      peakDecelG: peakDecel < brakingThresholdG ? 0 : peakDecel,
      path: <GeoPoint>[
        for (final StoredSample sample in samples) sample.position,
      ],
    );
  }

  /// Three equal-distance phase durations, which sum to the sector's own.
  static List<LapTime> _phaseDurations(List<StoredSample> samples) {
    final List<double> cumulative = _cumulativeMetres(samples);
    final double total = cumulative.last;
    final double start = samples.first.elapsedS;
    final double end = samples.last.elapsedS;

    // A sector with no distance (GPS stuck) can't be divided; give the whole
    // duration to the first phase rather than dividing by zero.
    if (total <= 0) {
      return <LapTime>[
        LapTime.fromMilliseconds(((end - start) * 1000).round()),
        const LapTime.zero(),
        const LapTime.zero(),
      ];
    }

    final List<double> boundaries = <double>[
      start,
      _timeAtDistance(samples, cumulative, total / 3),
      _timeAtDistance(samples, cumulative, total * 2 / 3),
      end,
    ];
    return <LapTime>[
      for (int i = 0; i < 3; i++)
        LapTime.fromMilliseconds(
          ((boundaries[i + 1] - boundaries[i]) * 1000).round(),
        ),
    ];
  }

  /// Sample indices bounding each sector, inclusive of both ends.
  static List<int> _sectorSampleBounds(
    List<StoredSample> samples,
    List<GeoSegment> splitLines,
    int sectorCount,
  ) {
    final List<double> times = <double>[
      for (final LapTime time in LapAnalysis.sectorTimesFor(
        samples: samples,
        splitLines: splitLines,
      ))
        time.milliseconds / 1000,
    ];

    // Walk the cumulative sector durations back onto sample indices. Using the
    // durations rather than re-deriving crossings keeps this in step with
    // whatever rule sectorTimesFor applied, split lines or thirds.
    final List<int> bounds = <int>[0];
    double elapsed = samples.first.elapsedS;
    for (int i = 0; i < sectorCount - 1; i++) {
      elapsed += times[i];
      bounds.add(_indexAtTime(samples, elapsed));
    }
    bounds.add(samples.length - 1);
    return bounds;
  }

  static int _indexAtTime(List<StoredSample> samples, double elapsedS) {
    for (int i = 0; i < samples.length; i++) {
      if (samples[i].elapsedS >= elapsedS) return i;
    }
    return samples.length - 1;
  }

  static List<double> _cumulativeMetres(List<StoredSample> samples) {
    final List<double> cumulative = <double>[0];
    for (int i = 1; i < samples.length; i++) {
      cumulative.add(
        cumulative.last +
            haversineBetween(
              samples[i - 1].position,
              samples[i].position,
            ).metres,
      );
    }
    return cumulative;
  }

  static double _timeAtDistance(
    List<StoredSample> samples,
    List<double> cumulative,
    double target,
  ) {
    for (int i = 1; i < cumulative.length; i++) {
      if (cumulative[i] >= target) {
        final double span = cumulative[i] - cumulative[i - 1];
        final double fraction = span <= 0
            ? 0
            : (target - cumulative[i - 1]) / span;
        final double t1 = samples[i - 1].elapsedS;
        final double t2 = samples[i].elapsedS;
        return t1 + (t2 - t1) * fraction;
      }
    }
    return samples.last.elapsedS;
  }
}
