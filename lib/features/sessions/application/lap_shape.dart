import 'dart:math' as math;
import 'dart:ui';

import '../../../core/units/geo_point.dart';
import 'ghost_lap.dart';
import 'lap_analysis.dart';

/// Where the lap went, as evenly spaced posts to draw it through.
///
/// Even in distance rather than time, so the slow corners, where the samples
/// bunch up, are no more finely drawn than the straights.
class LapShape {
  const LapShape._({required this.posts, required this.metres});

  /// Null for a lap that went nowhere.
  /// Shapes to be drawn together share an [origin].
  static LapShape? from(
    List<GeoPoint> positions,
    List<double> metres, {
    GeoPoint? origin,
  }) {
    if (positions.length < 2 || metres.last <= 0) return null;
    origin ??= positions.first;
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

  /// The end of [a] and the start of [b], cut [reachM] from the start line, for
  /// a car that is leaving one and joining the other. [aFromM] is where [a]
  /// began, by the lap being driven. [join] does the same for the posts'
  /// colours.
  static LapShape across(
    LapShape a,
    LapShape b, {
    required double aFromM,
    required double fromM,
    required double toM,
  }) {
    final double joint = aFromM + a.metres.last;
    return LapShape._(
      posts: join(a, b, a.posts, b.posts, fromM: fromM, toM: toM),
      metres: join(
        a,
        b,
        <double>[for (final double m in a.metres) m + aFromM],
        <double>[for (final double m in b.metres) m + joint],
        fromM: fromM,
        toM: toM,
      ),
    );
  }

  /// One entry for each post of [a] past [fromM], then of [b] up to [toM], by
  /// each lap's own distance.
  static List<T> join<T>(
    LapShape a,
    LapShape b,
    List<T> ofA,
    List<T> ofB, {
    required double fromM,
    required double toM,
  }) => <T>[
    for (int i = 0; i < ofA.length; i++)
      if (a.metres[i] >= fromM) ofA[i],
    // The first is where the other lap ended.
    for (int i = 1; i < ofB.length; i++)
      if (b.metres[i] <= toM) ofB[i],
  ];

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

/// How two laps stood at one post of a [LapShape].
enum LapTone {
  lost,
  gained,

  /// Both going through at the same speed.
  even,
}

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
