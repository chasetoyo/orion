import 'dart:math' as math;
import 'dart:ui';

import '../../../core/units/geo_point.dart';
import 'ghost_lap.dart';
import 'lap_analysis.dart';
import 'lap_turns.dart';

/// Where the lap went, as evenly spaced posts to draw it through.
///
/// Even in distance rather than time, so the slow corners, where the samples
/// bunch up, are no more finely drawn than the straights.
class LapShape {
  const LapShape._({required this.posts, required this.metres});

  /// Null for a lap that went nowhere.
  static LapShape? from(List<GeoPoint> positions, List<double> metres) {
    if (positions.length < 2 || metres.last <= 0) return null;
    final GeoPoint origin = positions.first;
    final double lngScale =
        _metresPerDegree * math.cos(origin.latitude * math.pi / 180);
    final List<double> at = <double>[
      for (int i = 0; i <= steps; i++) metres.last * i / steps,
    ];
    return LapShape._(
      metres: at,
      posts: <Offset>[
        for (final double m in at)
          if (LapAnalysis.bracketFor(metres, m) case (
            final int i,
            final double t,
          ))
            Offset(
              (_lerp(positions[i].longitude, positions[i + 1].longitude, t) -
                      origin.longitude) *
                  lngScale,
              // South is down, as on a map.
              (origin.latitude -
                      _lerp(
                        positions[i].latitude,
                        positions[i + 1].latitude,
                        t,
                      )) *
                  _metresPerDegree,
            ),
      ],
    );
  }

  /// Enough that one corner on its own is still round.
  static const int steps = 600;
  static const double _metresPerDegree = 111195;

  /// Metres east and south of the first.
  final List<Offset> posts;

  /// Each post's distance into the lap.
  final List<double> metres;

  /// Which post is [atM] into the lap, and how far on to the next.
  (int, double) bracket(double atM) => LapAnalysis.bracketFor(metres, atM);

  Offset pointAt(double atM) {
    final (int i, double t) = bracket(atM);
    return Offset.lerp(posts[i], posts[i + 1], t)!;
  }
}

/// What was happening at one post of a [LapShape], which is its colour.
enum LapTone {
  lost,
  gained,

  /// Two laps going through at the same speed.
  even,
  braking,
  steady,
  accelerating,

  /// A lap that cannot say.
  plain,
}

/// [phases], one per sample at [metres], read off at each post of [shape].
List<LapTone> phaseTones(
  List<DrivePhase>? phases, {
  required LapShape shape,
  required List<double> metres,
}) => <LapTone>[
  for (final double m in shape.metres)
    if (LapAnalysis.bracketFor(metres, m) case (final int i, final double t))
      switch (phases?[t < 0.5 ? i : i + 1]) {
        null => LapTone.plain,
        DrivePhase.braking => LapTone.braking,
        DrivePhase.steady => LapTone.steady,
        DrivePhase.accelerating => LapTone.accelerating,
      },
];

/// Where the gap to [ghost] was growing, and where it was closing.
///
/// The change rather than the gap itself: a lap that lost half a second in
/// the first corner and nothing since should point at that corner.
List<LapTone> gapTones(
  GhostLap ghost, {
  required LapShape shape,
  required List<double> metres,
  required List<double> elapsedS,
}) {
  final int last = shape.metres.length - 1;
  final List<double> gaps = <double>[
    for (int s = 0; s <= last; s++)
      if (LapAnalysis.bracketFor(metres, shape.metres[s]) case (
        final int i,
        final double t,
      ))
        ghost.gapMsAt(
          share: s / last,
          seconds: _lerp(elapsedS[i], elapsedS[i + 1], t),
        ),
  ];
  List<double> rates = <double>[
    for (int s = 0; s <= last; s++)
      gaps[math.min(last, s + _reach)] - gaps[math.max(0, s - _reach)],
  ];
  // Twice, which takes out the steps the GPS puts in without moving a peak.
  for (int pass = 0; pass < 2; pass++) {
    rates = <double>[
      for (int s = 0; s <= last; s++) _mean(rates, s - _blur, s + _blur),
    ];
  }
  double most = 0;
  for (final double r in rates) {
    most = math.max(most, r.abs());
  }
  final double least = math.max(_flatMs, most * _evenShare);
  return <LapTone>[
    for (final double r in rates)
      r.abs() < least
          ? LapTone.even
          : r > 0
          ? LapTone.lost
          : LapTone.gained,
  ];
}

/// How many posts either side a change is measured over, and averaged over.
const int _reach = 7;
const int _blur = 10;

/// Changing by less than this is two laps keeping pace, as is changing by
/// less than [_evenShare] of the most the gap ever did.
const double _flatMs = 8;
const double _evenShare = 0.18;

double _mean(List<double> of, int from, int to) {
  final int a = math.max(0, from);
  final int b = math.min(of.length - 1, to);
  double sum = 0;
  for (int i = a; i <= b; i++) {
    sum += of[i];
  }
  return sum / (b - a + 1);
}

double _lerp(double a, double b, double t) => a + (b - a) * t;
