import 'dart:math' as math;
import 'dart:ui';

import '../../../core/units/geo_point.dart';
import 'ghost_lap.dart';
import 'lap_analysis.dart';
import 'playback_channel.dart';

/// Where the lap went, as evenly spaced posts for a wall to stand on.
///
/// Even in distance rather than time, so the slow corners, where the samples
/// bunch up, are no more finely drawn than the straights.
class WallPath {
  const WallPath._({required this.posts, required this.metres});

  /// Null for a lap that went nowhere.
  static WallPath? from(List<GeoPoint> positions, List<double> metres) {
    if (positions.length < 2 || metres.last <= 0) return null;
    final GeoPoint origin = positions.first;
    final double lngScale =
        _metresPerDegree * math.cos(origin.latitude * math.pi / 180);
    final List<double> at = <double>[
      for (int i = 0; i <= steps; i++) metres.last * i / steps,
    ];
    return WallPath._(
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

  /// Enough that a hairpin is still round, few enough to draw in one go.
  static const int steps = 180;
  static const double _metresPerDegree = 111195;

  /// Metres east and south of the first.
  final List<Offset> posts;

  /// Each post's distance into the lap.
  final List<double> metres;

  /// The turn that lays the lap's longest way across the screen.
  double get broadside {
    Offset sum = Offset.zero;
    for (final Offset p in posts) {
      sum += p;
    }
    final Offset mean = sum / posts.length.toDouble();
    double xx = 0;
    double yy = 0;
    double xy = 0;
    for (final Offset p in posts) {
      final Offset d = p - mean;
      xx += d.dx * d.dx;
      yy += d.dy * d.dy;
      xy += d.dx * d.dy;
    }
    return -math.atan2(2 * xy, xx - yy) / 2;
  }

  /// Which post is [atM] into the lap, and how far on to the next.
  (int, double) bracket(double atM) => LapAnalysis.bracketFor(metres, atM);
}

/// What the wall says at one post.
///
/// [height] runs 0 to 1. [tone] does too for a channel, low to high; for the
/// gap it is -1 where time was gained and 1 where it was lost. Null is no
/// reading.
typedef WallPost = ({double height, double? tone});

/// A wall drawn from a channel's readings, with the values at each end of its
/// colours.
class TrackWall {
  const TrackWall({required this.posts, this.low = 0, this.high = 0});

  /// [values] are a reading per sample, at [metres] into the lap.
  factory TrackWall.ofChannel(
    PlaybackChannel channel,
    List<double?> values, {
    required WallPath path,
    required List<double> metres,
  }) {
    // Left and right are the same effort, so cornering stands up either way.
    final bool eitherWay = channel.id == PlaybackChannel.lateralGId;
    double? read(double? v) =>
        v == null || !v.isFinite ? null : (eitherWay ? v.abs() : v);
    double low = double.infinity;
    double high = double.negativeInfinity;
    for (final double? value in values) {
      final double? v = read(value);
      if (v == null) continue;
      low = math.min(low, v);
      high = math.max(high, v);
    }
    if (low > high) {
      return TrackWall(
        posts: List<WallPost>.filled(path.posts.length, (
          height: 0,
          tone: null,
        )),
      );
    }
    if (eitherWay) low = 0;
    // A reading that hardly moved is not stretched into hills.
    final double span = math.max(
      high - low,
      math.max(channel.minSpan(high.abs()), 1e-9),
    );
    return TrackWall(
      low: low,
      high: high,
      posts: <WallPost>[
        for (final double m in path.metres)
          switch (LapAnalysis.bracketFor(metres, m)) {
            (final int i, final double t) => switch ((
              read(values[i]),
              read(values[i + 1]),
            )) {
              (final double a, final double b) => _post(
                (_lerp(a, b, t) - low) / span,
              ),
              (final double a, null) when t < 0.5 => _post((a - low) / span),
              (null, final double b) when t >= 0.5 => _post((b - low) / span),
              _ => (height: 0, tone: null),
            },
          },
      ],
    );
  }

  /// Tallest where the gap to [ghost] was changing fastest.
  ///
  /// The change rather than the gap itself: a lap that lost half a second in
  /// the first corner and nothing since should point at that corner.
  factory TrackWall.ofGap(
    GhostLap ghost, {
    required WallPath path,
    required List<double> metres,
    required List<double> elapsedS,
  }) {
    final int last = path.metres.length - 1;
    final List<double> gaps = <double>[
      for (int s = 0; s <= last; s++)
        if (LapAnalysis.bracketFor(metres, path.metres[s]) case (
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
        gaps[math.min(last, s + 2)] - gaps[math.max(0, s - 2)],
    ];
    // Twice, which takes out the steps the GPS puts in without moving a peak.
    for (int pass = 0; pass < 2; pass++) {
      rates = <double>[
        for (int s = 0; s <= last; s++) _mean(rates, s - 3, s + 3),
      ];
    }
    double most = _flatMs;
    for (final double r in rates) {
      most = math.max(most, r.abs());
    }
    return TrackWall(
      posts: <WallPost>[
        for (final double r in rates)
          (height: r.abs() / most, tone: r > 0 ? 1 : -1),
      ],
    );
  }

  /// Two laps that never differ by more than this are drawn flat.
  static const double _flatMs = 8;

  final List<WallPost> posts;
  final double low;
  final double high;

  double heightAt(int post, double t) =>
      _lerp(posts[post].height, posts[post + 1].height, t);

  static WallPost _post(double share) {
    final double u = share.clamp(0, 1);
    return (height: _floor + (1 - _floor) * u, tone: u);
  }

  /// The lowest reading still stands a little proud of the track.
  static const double _floor = 0.08;

  static double _mean(List<double> of, int from, int to) {
    final int a = math.max(0, from);
    final int b = math.min(of.length - 1, to);
    double sum = 0;
    for (int i = a; i <= b; i++) {
      sum += of[i];
    }
    return sum / (b - a + 1);
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;
