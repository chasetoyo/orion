import 'dart:math' as math;
import 'dart:ui';

import '../../../core/units/geo_point.dart';
import 'lap_analysis.dart';
import 'lap_motion.dart';
import 'lap_turns.dart';
import 'playback_channel.dart';
import 'playback_lap.dart';

/// A lap ready to be driven along: its line on flat ground, smooth enough to
/// sit a camera on, and the G the car was under.
class DriveLap {
  DriveLap._({
    required this.line,
    required this.motion,
    required this.values,
    required this.loads,
    this.phases,
    this.scales,
    this.before,
    this.after,
  });

  /// Null for a lap that went nowhere. [origin] is shared by two laps that are
  /// to be drawn together. [drivenM] is how far the car had come before it.
  static DriveLap? from({
    required LapMotion motion,
    required Map<String, List<double?>> values,
    required GeoPoint origin,
    List<DrivePhase>? phases,
    SessionScales? scales,
    double drivenM = 0,
  }) {
    if (motion.metres.last <= 0) return null;
    return DriveLap._(
      line: DriveLine._from(motion, origin, drivenM),
      motion: motion,
      values: values,
      loads: _loadsOf(values),
      phases: phases,
      scales: scales,
    );
  }

  /// This lap with the ones it was driven between, so the road carries on
  /// over the start line in both directions. Either can be null.
  DriveLap between(DriveLap? before, DriveLap? after) => DriveLap._(
    line: line._between(before?.line, after?.line),
    motion: motion,
    values: values,
    loads: loads,
    phases: phases,
    scales: scales,
    before: before,
    after: after,
  );

  /// The laps either side, when the car drove straight through.
  final DriveLap? before;
  final DriveLap? after;

  /// What the car was doing, one per sample. Null when the lap cannot say.
  final List<DrivePhase>? phases;

  /// The session's, so a dial does not change scale from lap to lap.
  final SessionScales? scales;

  /// What the car was doing [atM] in, over the line into the laps either side.
  DrivePhase? phaseAt(double atM) {
    if (atM < 0) {
      if (before case final DriveLap b) return b.phaseAt(b.line.lengthM + atM);
    }
    if (atM >= line.lengthM) {
      if (after case final DriveLap a) return a.phaseAt(atM - line.lengthM);
    }
    final List<DrivePhase>? phases = this.phases;
    if (phases == null) return null;
    final (int i, double t) = LapAnalysis.bracketFor(
      metres,
      atM % line.lengthM,
    );
    return phases[t < 0.5 ? i : i + 1];
  }

  final DriveLine line;
  final LapMotion motion;

  List<double> get elapsedS => motion.elapsedS;

  /// Each sample's distance into the lap.
  List<double> get metres => motion.metres;
  final Map<String, List<double?>> values;

  /// The G at each sample, right and forward. Null when the lap has none worth
  /// showing, as some imports do not.
  final List<Offset>? loads;

  /// [loads] without the points too close together to see, for drawing the
  /// whole lap on every frame.
  late final List<Offset> loadTrace = <Offset>[
    ...?loads?.fold<List<Offset>>(
      <Offset>[],
      (List<Offset> kept, Offset g) =>
          kept.isEmpty || (g - kept.last).distance >= _seenG
          ? (kept..add(g))
          : kept,
    ),
  ];

  /// The hardest the lap, or its session, pulled.
  late final double peakG = <Offset>[...?loads].fold(
    scales?.peakG ?? 0,
    (double top, Offset g) => math.max(top, g.distance),
  );

  final Map<String, double> _peaks = <String, double>{};

  /// A channel's highest reading in the lap, or its session. Zero when it has none.
  double peakOf(String? channelId) => channelId == null
      ? 0
      : _peaks.putIfAbsent(
          channelId,
          () => <double?>[...?values[channelId]].fold(
            scales?.peakOf(channelId) ?? 0,
            (double top, double? v) => math.max(top, v ?? 0),
          ),
        );

  static const double _seenG = 0.05;

  double metresAt(double seconds) => motion.metresAt(seconds);

  Offset? loadAt(double seconds) {
    final List<Offset>? loads = this.loads;
    if (loads == null) return null;
    final (int i, double t) = LapAnalysis.bracketFor(elapsedS, seconds);
    return Offset.lerp(loads[i], loads[i + 1], t);
  }

  /// A channel's reading [seconds] in. Across a hole, the nearer side.
  double? valueAt(String channelId, double seconds) {
    final List<double?>? of = values[channelId];
    if (of == null) return null;
    final (int i, double t) = LapAnalysis.bracketFor(elapsedS, seconds);
    final double? a = of[i];
    final double? b = of[i + 1];
    if (a == null || b == null) return t < 0.5 ? a ?? b : b ?? a;
    return a + (b - a) * t;
  }

  /// Averaged a little, as the braking colours are: a bump is not a load.
  static List<Offset>? _loadsOf(Map<String, List<double?>> values) {
    final List<double?>? right = values[PlaybackChannel.lateralGId];
    final List<double?>? forward = values[PlaybackChannel.longitudinalGId];
    if (right == null || forward == null) return null;
    final List<Offset> raw = <Offset>[
      for (int i = 0; i < right.length; i++)
        Offset(right[i] ?? 0, forward[i] ?? 0),
    ];
    if (!raw.any((Offset g) => g.distance > 0.1)) return null;
    return _smoothed(raw, 2, wrap: false);
  }
}

/// A lap's line, in metres east and south, by distance along it.
class DriveLine {
  const DriveLine._({
    required this.points,
    required this.lengthM,
    required this.joins,
    this.drivenM = 0,
    this.before,
    this.after,
  });

  factory DriveLine._from(LapMotion motion, GeoPoint origin, double drivenM) {
    final double lngScale =
        _metresPerDegree * math.cos(origin.latitude * math.pi / 180);
    final double length = motion.metres.last;
    final int steps = (length / _stepM).ceil().clamp(2, 6000);
    // The road either side of the lap, where it is known, is rounded off with
    // it, so that two laps meet at the line.
    int beside(double knownM) => knownM < _stepM * 2
        ? 0
        : math.min(_besideSteps, knownM * steps ~/ length);
    final int lead = beside(motion.knownBeforeM);
    final int tail = beside(motion.knownAfterM);
    final List<Offset> points = <Offset>[
      for (int s = -lead; s <= steps + tail; s++)
        if (motion.pointAt(length * s / steps) case final GeoPoint p)
          Offset(
            (p.longitude - origin.longitude) * lngScale,
            (origin.latitude - p.latitude) * _metresPerDegree,
          ),
    ];
    final bool joins =
        length > _joinM * 4 &&
        (points[lead] - points[lead + steps]).distance < _joinM;
    // A phone fixes its place once a second, which is a corner every forty
    // metres of a straight. Rounded off by about that spacing, and by no more
    // than it takes, so a hairpin keeps its shape.
    final double spacing = length / (motion.fixCount - 1);
    final int reach = ((spacing * 0.4).clamp(4, 16) / _stepM).round();
    List<Offset> smooth = points;
    for (int pass = 0; pass < 3; pass++) {
      smooth = _smoothed(smooth, reach, wrap: joins && lead + tail == 0);
    }
    return DriveLine._(
      points: smooth.sublist(lead, lead + steps + 1),
      lengthM: length,
      joins: joins,
      drivenM: drivenM,
    );
  }

  DriveLine _between(DriveLine? before, DriveLine? after) => DriveLine._(
    points: points,
    lengthM: lengthM,
    joins: joins,
    drivenM: drivenM,
    before: before,
    after: after,
  );

  static const double _metresPerDegree = 111195;
  static const double _stepM = 3;

  /// More than the rounding reaches in all its passes.
  static const int _besideSteps = 20;
  static const double _joinM = 60;

  /// Evenly spaced over [lengthM].
  final List<Offset> points;
  final double lengthM;

  /// The lap ends where it began, so the road runs on past the line.
  final bool joins;

  /// How far the car had come before this lap, which keeps marks on the road
  /// evenly spaced over the start line.
  final double drivenM;

  /// The lines driven just before and just after this one.
  final DriveLine? before;
  final DriveLine? after;

  /// Whether there is road [atM] in.
  bool reaches(double atM) =>
      joins ||
      (atM >= 0 || before != null) && (atM <= lengthM || after != null);

  /// Where the line is [atM] in. Past either end it carries on into the next
  /// lap, or round this one, or stops.
  Offset pointAt(double atM) {
    if (atM < 0) {
      if (before case final DriveLine b) return b.pointAt(b.lengthM + atM);
    }
    if (atM >= lengthM) {
      if (after case final DriveLine a) return a.pointAt(atM - lengthM);
    }
    final double m = joins ? atM % lengthM : atM.clamp(0, lengthM).toDouble();
    final double at = m / lengthM * (points.length - 1);
    final int i = at.floor().clamp(0, points.length - 2);
    return Offset.lerp(points[i], points[i + 1], at - i)!;
  }

  /// The way the line runs [atM] in, as a unit vector.
  Offset headingAt(double atM) {
    final double m = reaches(atM - _headingM) && reaches(atM + _headingM)
        ? atM
        : atM.clamp(_headingM, math.max(_headingM, lengthM - _headingM));
    final Offset along = pointAt(m + _headingM) - pointAt(m - _headingM);
    return along.distance < 0.01 ? const Offset(0, -1) : along / along.distance;
  }

  static const double _headingM = 4;
}

/// Each of [of] averaged with [reach] either side.
List<Offset> _smoothed(List<Offset> of, int reach, {required bool wrap}) {
  final int n = of.length;
  return <Offset>[
    for (int i = 0; i < n; i++)
      if (wrap || (i >= reach && i < n - reach))
        _sum(<Offset>[for (int k = -reach; k <= reach; k++) of[(i + k) % n]]) /
            (reach * 2 + 1)
      else
        // Fewer to each side near an end, so the end itself stays put.
        _sum(<Offset>[
              for (
                int k = -math.min(i, n - 1 - i);
                k <= math.min(i, n - 1 - i);
                k++
              )
                of[i + k],
            ]) /
            (math.min(i, n - 1 - i) * 2 + 1),
  ];
}

Offset _sum(List<Offset> of) =>
    of.fold(Offset.zero, (Offset sum, Offset o) => sum + o);
