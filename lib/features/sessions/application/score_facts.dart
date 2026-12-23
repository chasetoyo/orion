import 'dart:math' as math;

import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';

/// The few plain numbers each score's caption is built from, worked out from
/// the session's own laps.
///
/// The server sends a score and, sometimes, a reason it couldn't make one. It
/// does not send the arithmetic a driver can check — "±1.14s around 1:41.92"
/// — so that is done here, over the laps the scorer itself counts: closed,
/// clean, and not the out lap.
class ScoreFacts {
  const ScoreFacts._({
    required this.racingLaps,
    required this.meanMs,
    required this.spreadMs,
    required this.slopeMsPerLap,
    required this.interceptMs,
    required this.endChangeFraction,
  });

  factory ScoreFacts.of(List<StoredLap> laps) {
    final List<StoredLap> racing = <StoredLap>[
      for (final StoredLap lap in laps)
        if (!lap.isOutLap && lap.isClosed && lap.quality.isClean) lap,
    ];
    if (racing.isEmpty) {
      return const ScoreFacts._(
        racingLaps: <StoredLap>[],
        meanMs: null,
        spreadMs: null,
        slopeMsPerLap: null,
        interceptMs: null,
        endChangeFraction: null,
      );
    }

    final List<double> times = <double>[
      for (final StoredLap lap in racing) lap.durationMs!.toDouble(),
    ];
    final double mean =
        times.reduce((double a, double b) => a + b) / times.length;
    final double variance = times.length < 2
        ? 0
        : times
                  .map((double t) => (t - mean) * (t - mean))
                  .reduce((double a, double b) => a + b) /
              (times.length - 1);

    double? slope;
    double? intercept;
    double? endChange;
    if (racing.length >= 3) {
      // Least squares over lap index, so one wild lap moves the line rather
      // than deciding it.
      final double n = racing.length.toDouble();
      double sumX = 0;
      double sumY = 0;
      double sumXY = 0;
      double sumXX = 0;
      for (int i = 0; i < racing.length; i++) {
        sumX += i;
        sumY += times[i];
        sumXY += i * times[i];
        sumXX += i * i.toDouble();
      }
      final double denominator = n * sumXX - sumX * sumX;
      if (denominator != 0) {
        slope = (n * sumXY - sumX * sumY) / denominator;
        intercept = (sumY - slope * sumX) / n;
        final double first = intercept;
        final double last = intercept + slope * (n - 1);
        if (first > 0) endChange = (last - first) / first;
      }
    }

    return ScoreFacts._(
      racingLaps: racing,
      meanMs: mean,
      spreadMs: math.sqrt(variance),
      slopeMsPerLap: slope,
      interceptMs: intercept,
      endChangeFraction: endChange,
    );
  }

  /// The laps the figures are taken over, in lap order.
  final List<StoredLap> racingLaps;

  /// Mean racing lap.
  final double? meanMs;

  /// One standard deviation of the racing laps.
  final double? spreadMs;

  /// Fitted change per lap: negative is getting faster. Needs three laps.
  final double? slopeMsPerLap;

  /// The fitted line at the first racing lap, so [slopeMsPerLap] can be drawn
  /// over the same laps it was fitted to. Null whenever the slope is.
  final double? interceptMs;

  /// The fitted line's last lap against its first, as a fraction: negative
  /// is faster by the end.
  final double? endChangeFraction;

  /// Whether [score] is the midpoint as the app shows it: no trend that stands
  /// out from the lap-to-lap variation.
  static bool isNoTrend(double score) => (score * 10).round() == 50;

  /// Whether the fitted line says the same thing as the Improvement [score].
  /// The server fits its own trend and discounts one that could be chance, so
  /// this line may only be quoted or drawn when the two agree.
  bool trendMatches(double? score) {
    final double? slope = slopeMsPerLap;
    if (score == null || slope == null || isNoTrend(score)) return false;
    return score > 5 ? slope < 0 : slope > 0;
  }

  /// Whether [durationMs] falls outside one standard deviation of the mean —
  /// the band the Consistency chart shades. False when there is no spread to
  /// measure against.
  bool isOutlier(int durationMs) {
    final double? mean = meanMs;
    final double? spread = spreadMs;
    if (mean == null || spread == null || spread == 0) return false;
    return (durationMs - mean).abs() > spread;
  }

  /// How far [best] sits off [reference], as a fraction: 0.013 is 1.3% off.
  static double? offReference(int? bestMs, int? referenceMs) {
    if (bestMs == null || referenceMs == null || referenceMs <= 0) return null;
    return (bestMs - referenceMs) / referenceMs;
  }
}

/// The headline over the four scores: the strongest and the weakest, named.
///
/// Null when fewer than two sub-scores exist to compare, or when they are
/// too close to call — "quick, not quick" says nothing.
({SessionScore strongest, SessionScore weakest})? scoreContrast(
  StoredSessionSummary summary,
) {
  final List<(SessionScore, double)> present = <(SessionScore, double)>[
    for (final SessionScore score in SessionScore.subScores)
      if (summary.score(score) case final double value) (score, value),
  ];
  if (present.length < 2) return null;
  present.sort(
    ((SessionScore, double) a, (SessionScore, double) b) =>
        b.$2.compareTo(a.$2),
  );
  if (present.first.$2 - present.last.$2 < 1) return null;
  return (strongest: present.first.$1, weakest: present.last.$1);
}
