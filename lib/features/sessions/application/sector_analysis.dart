import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';
import 'lap_analysis.dart';
import 'sessions_providers.dart' show LapKey;

/// Per-sector coaching: what each sector cost, which part of it leaked the
/// time, and the one thing worth changing.
///
/// **The time delta is the truth.** Everything is measured against a pass that
/// actually happened, never against an absolute target: there is no "good"
/// cornering speed in the abstract, only faster or slower than something the
/// driver has already driven.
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
enum SectorPhase { entry, middle, exit }

/// The one change worth making in a sector. Each is chosen by what was
/// measured, so a tip can never contradict the figures printed beside it.
enum SectorTip {
  brakeHarder,

  /// Braking already matches, so the time goes before or after the peak.
  brakeLater,

  /// The quicker pass went in without braking.
  brakeLess,

  /// Neither pass braked.
  carrySpeedIn,
  carrySpeedMiddle,

  /// The slowest point already matches.
  smootherMiddle,
  powerSooner,

  /// The exit speed already matches, but takes longer to reach.
  powerEarlier,
}

/// One sample of a pass, placed by how far through the sector it is, 0–1.
/// Distance rather than time, so the same value is the same place on the track
/// in any lap.
typedef SectorPoint = ({double progress, double speedMph, GeoPoint position});

/// Everything one lap's pass through one sector can be measured for.
@immutable
class SectorPass {
  const SectorPass({
    required this.index,
    required this.lapNumber,
    required this.duration,
    required this.phases,
    required this.minSpeedMph,
    required this.exitSpeedMph,
    required this.peakDecelG,
    required this.trace,
  });

  final int index;
  final int lapNumber;
  final LapTime duration;

  /// One duration per [SectorPhase], in order. Always three entries.
  final List<LapTime> phases;

  /// The slowest point in the sector — the corner, on any sector that has one.
  final double minSpeedMph;

  final double exitSpeedMph;

  /// Strongest deceleration, as a positive number. Inferred from longitudinal
  /// G, so it includes engine braking and downhill sections, not just the
  /// brake pedal.
  final double peakDecelG;

  /// The samples themselves, in order.
  final List<SectorPoint> trace;

  LapTime phase(SectorPhase which) => phases[which.index];
}

/// One phase of a sector against the reference's.
@immutable
class PhaseVerdict {
  const PhaseVerdict({
    required this.phase,
    required this.deltaMs,
    required this.yours,
    required this.reference,
  });

  final SectorPhase phase;

  /// Signed milliseconds against the reference, positive meaning slower.
  final int deltaMs;

  /// The measurement that explains the time: peak braking in G on entry, the
  /// lowest speed in mph through the middle, the leaving speed in mph on exit.
  final double yours;
  final double reference;

  SectorTip get tip => switch (phase) {
    // A twentieth less is a real difference; anything closer is noise.
    SectorPhase.entry when reference <= 0 =>
      yours > 0 ? SectorTip.brakeLess : SectorTip.carrySpeedIn,
    SectorPhase.entry =>
      yours < reference * 0.95 ? SectorTip.brakeHarder : SectorTip.brakeLater,
    SectorPhase.middle =>
      _isSlower ? SectorTip.carrySpeedMiddle : SectorTip.smootherMiddle,
    SectorPhase.exit =>
      _isSlower ? SectorTip.powerSooner : SectorTip.powerEarlier,
  };

  /// Speeds are shown whole, so less than one apart would print as equal.
  bool get _isSlower => reference - yours >= 1;
}

/// One sector against the reference's.
@immutable
class SectorVerdict {
  const SectorVerdict({
    required this.index,
    required this.duration,
    required this.referenceDuration,
    required this.phases,
    required this.trace,
    required this.referenceTrace,
    required this.referenceLapNumber,
  });

  /// Under this, the gap is within what a 10 Hz GPS trace can place a sector
  /// boundary to, and a tip would be coaching noise.
  static const int onPaceMs = 50;

  final int index;
  final LapTime duration;
  final LapTime referenceDuration;

  /// One per [SectorPhase], in order.
  final List<PhaseVerdict> phases;

  final List<SectorPoint> trace;
  final List<SectorPoint> referenceTrace;

  /// The lap the reference pass came from.
  final int referenceLapNumber;

  /// Where to start reading the speed trace: the biggest speed deficit in the
  /// phase that lost the most time, or the middle of it when speed matched.
  double get widestGapAt {
    final int phase = (focus ?? phases[1]).phase.index;
    double at = (phase + 0.5) / 3;
    double widest = 0;
    for (int i = 0; i <= 20; i++) {
      final double progress = (phase + i / 20) / 3;
      final double gap =
          SectorAnalysis.speedAt(referenceTrace, progress) -
          SectorAnalysis.speedAt(trace, progress);
      if (gap > widest) {
        widest = gap;
        at = progress;
      }
    }
    return at;
  }

  int get deltaMs => duration.differenceTo(referenceDuration);

  /// The phase that lost the most time, or null when the sector is on pace.
  PhaseVerdict? get focus => deltaMs < onPaceMs
      ? null
      : phases.reduce(
          (PhaseVerdict a, PhaseVerdict b) => b.deltaMs > a.deltaMs ? b : a,
        );
}

/// A whole session, sector by sector.
@immutable
class SessionAnalysis {
  const SessionAnalysis({
    required this.sectors,
    required this.lapNumber,
    required this.reference,
    required this.isDerivedSectors,
    required this.samples,
    this.referenceMissing = false,
  });

  /// Biggest loss first.
  final List<SectorVerdict> sectors;

  /// The analysed lap as recorded, to play it back.
  final List<StoredSample> samples;

  /// The lap being analysed: the session's quickest clean one.
  final int lapNumber;

  /// Null when each sector is measured against the best pass through *that*
  /// sector rather than against one lap: the theoretical best, which no
  /// single lap may have strung together.
  final LapKey? reference;

  /// The chosen lap couldn't be loaded or measured, so the best sectors stand
  /// in for it.
  final bool referenceMissing;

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
}

abstract final class SectorAnalysis {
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

    // sectorTimesFor gives durations; measuring needs the samples between
    // them. Times are kept exact for the phases, because snapping an edge to
    // the nearest sample moves it by up to a tenth of a second, as much as the
    // losses being coached.
    final List<double> edges = <double>[samples.first.elapsedS];
    for (final LapTime time in sectorTimes) {
      edges.add(edges.last + time.milliseconds / 1000);
    }
    final List<int> bounds = <int>[
      0,
      for (int i = 1; i < sectorTimes.length; i++)
        _indexAtTime(samples, edges[i]),
      samples.length - 1,
    ];
    final List<double> cumulative = _cumulativeMetres(samples);

    return <SectorPass>[
      for (int i = 0; i < sectorTimes.length; i++)
        if (_measure(
              samples.sublist(bounds[i], bounds[i + 1] + 1),
              index: i,
              lapNumber: lapNumber,
              duration: sectorTimes[i],
              phases: _phaseDurations(
                samples,
                cumulative,
                edges[i],
                edges[i + 1],
              ),
              trace: _trace(
                samples,
                cumulative,
                (bounds[i], bounds[i + 1]),
                (edges[i], edges[i + 1]),
              ),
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

  /// One lap's sectors against [reference], biggest loss first. A sector the
  /// reference never drove is dropped rather than guessed at.
  static List<SectorVerdict> compare({
    required List<SectorPass> lap,
    required List<SectorPass> reference,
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
            trace: pass.trace,
            referenceTrace: against.trace,
            referenceLapNumber: against.lapNumber,
            phases: <PhaseVerdict>[
              for (final SectorPhase phase in SectorPhase.values)
                PhaseVerdict(
                  phase: phase,
                  deltaMs: pass.phase(phase).differenceTo(against.phase(phase)),
                  yours: _reading(pass, phase),
                  reference: _reading(against, phase),
                ),
            ],
          ),
    ]..sort(
      (SectorVerdict a, SectorVerdict b) => b.deltaMs.compareTo(a.deltaMs),
    );
  }

  static double _reading(SectorPass pass, SectorPhase phase) => switch (phase) {
    SectorPhase.entry => pass.peakDecelG,
    SectorPhase.middle => pass.minSpeedMph,
    SectorPhase.exit => pass.exitSpeedMph,
  };

  static SectorPass? _measure(
    List<StoredSample> samples, {
    required int index,
    required int lapNumber,
    required LapTime duration,
    required List<LapTime> phases,
    required List<SectorPoint> trace,
  }) {
    if (samples.length < 2) return null;

    double minSpeed = samples.first.speedMph;
    double peakDecel = 0;
    for (final StoredSample sample in samples) {
      if (sample.speedMph < minSpeed) minSpeed = sample.speedMph;
      // Negative longitudinal G is deceleration; reported positive so a bigger
      // number always means more of the thing named.
      final double decel = -sample.accelX;
      if (decel > peakDecel) peakDecel = decel;
    }

    return SectorPass(
      index: index,
      lapNumber: lapNumber,
      duration: duration,
      phases: phases,
      trace: trace,
      minSpeedMph: minSpeed,
      exitSpeedMph: samples.last.speedMph,
      peakDecelG: peakDecel < brakingThresholdG ? 0 : peakDecel,
    );
  }

  /// Three equal-distance phase durations between two times of a lap, which
  /// sum to the sector's own.
  static List<LapTime> _phaseDurations(
    List<StoredSample> samples,
    List<double> cumulative,
    double startS,
    double endS,
  ) {
    final double from = _distanceAtTime(samples, cumulative, startS);
    final double length = _distanceAtTime(samples, cumulative, endS) - from;

    // A sector with no distance (GPS stuck) can't be divided; give the whole
    // duration to the first phase rather than dividing by zero.
    final List<double> boundaries = length <= 0
        ? <double>[startS, endS, endS, endS]
        : <double>[
            startS,
            _timeAtDistance(samples, cumulative, from + length / 3),
            _timeAtDistance(samples, cumulative, from + length * 2 / 3),
            endS,
          ];
    return <LapTime>[
      for (int i = 0; i < 3; i++)
        LapTime.fromMilliseconds(
          ((boundaries[i + 1] - boundaries[i]) * 1000).round(),
        ),
    ];
  }

  static List<SectorPoint> _trace(
    List<StoredSample> samples,
    List<double> cumulative,
    (int, int) bounds,
    (double, double) timesS,
  ) {
    final double from = _distanceAtTime(samples, cumulative, timesS.$1);
    final double length =
        _distanceAtTime(samples, cumulative, timesS.$2) - from;
    return <SectorPoint>[
      for (int i = bounds.$1; i <= bounds.$2; i++)
        (
          // Clamped: the edge samples sit just outside the exact boundary.
          progress: length <= 0
              ? 0
              : ((cumulative[i] - from) / length).clamp(0.0, 1.0),
          speedMph: samples[i].speedMph,
          position: samples[i].position,
        ),
    ];
  }

  /// The speed at [progress] through a sector, between the samples either side.
  static double speedAt(List<SectorPoint> trace, double progress) {
    if (trace.isEmpty) return 0;
    for (int i = 1; i < trace.length; i++) {
      final SectorPoint after = trace[i];
      if (after.progress < progress) continue;
      final SectorPoint before = trace[i - 1];
      final double span = after.progress - before.progress;
      final double t = span <= 0
          ? 0
          : ((progress - before.progress) / span).clamp(0.0, 1.0);
      return before.speedMph + (after.speedMph - before.speedMph) * t;
    }
    return trace.last.speedMph;
  }

  static double _distanceAtTime(
    List<StoredSample> samples,
    List<double> cumulative,
    double timeS,
  ) {
    for (int i = 1; i < samples.length; i++) {
      if (samples[i].elapsedS < timeS) continue;
      final double before = samples[i - 1].elapsedS;
      final double span = samples[i].elapsedS - before;
      final double fraction = span <= 0
          ? 0
          : ((timeS - before) / span).clamp(0.0, 1.0);
      return cumulative[i - 1] + (cumulative[i] - cumulative[i - 1]) * fraction;
    }
    return cumulative.last;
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
