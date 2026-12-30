import 'dart:math' as math;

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
    required this.chartedLaps,
    required this.meanMs,
    required this.spreadMs,
    required this.slopeMsPerLap,
    required this.interceptMs,
  });

  factory ScoreFacts.of(List<StoredLap> laps) {
    final List<StoredLap> racing = <StoredLap>[
      for (final StoredLap lap in laps)
        if (!lap.isOutLap && lap.isClosed && lap.quality.isClean) lap,
    ];
    final List<StoredLap> charted = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.isRaced) lap,
    ];
    if (racing.isEmpty) {
      return ScoreFacts._(
        racingLaps: const <StoredLap>[],
        chartedLaps: charted,
        meanMs: null,
        spreadMs: null,
        slopeMsPerLap: null,
        interceptMs: null,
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
      }
    }

    return ScoreFacts._(
      racingLaps: racing,
      chartedLaps: charted,
      meanMs: mean,
      spreadMs: math.sqrt(variance),
      slopeMsPerLap: slope,
      interceptMs: intercept,
    );
  }

  /// The laps the figures are taken over, in lap order.
  final List<StoredLap> racingLaps;

  /// Every lap a graph shows: [racingLaps] and the ones that don't count, such
  /// as a lap behind traffic. Not the out and in laps.
  final List<StoredLap> chartedLaps;

  /// The quickest of them. The first one, when two tie.
  int? get bestLapNumber {
    StoredLap? best;
    for (final StoredLap lap in racingLaps) {
      if (best == null || lap.durationMs! < best.durationMs!) best = lap;
    }
    return best?.lapNumber;
  }

  Set<int> get racingLapNumbers => <int>{
    for (final StoredLap lap in racingLaps) lap.lapNumber,
  };

  /// The mean of the first and of the last laps driven, over as many of each
  /// as there are without counting one twice, three at most. Null with fewer
  /// than two laps.
  ({int count, int firstMs, int lastMs})? get ends {
    final int count = math.min(3, racingLaps.length ~/ 2);
    if (count == 0) return null;
    int mean(Iterable<StoredLap> laps) =>
        (laps
                    .map((StoredLap l) => l.durationMs!)
                    .reduce((int a, int b) => a + b) /
                count)
            .round();
    return (
      count: count,
      firstMs: mean(racingLaps.take(count)),
      lastMs: mean(racingLaps.skip(racingLaps.length - count)),
    );
  }

  /// Mean racing lap.
  final double? meanMs;

  /// One standard deviation of the racing laps.
  final double? spreadMs;

  /// Fitted change per lap: negative is getting faster. Needs three laps.
  final double? slopeMsPerLap;

  /// The fitted line at the first racing lap, so [slopeMsPerLap] can be drawn
  /// over the same laps it was fitted to. Null whenever the slope is.
  final double? interceptMs;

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
}
