import '../../../../services/database/stored_session.dart';
import '../../application/score_facts.dart';
import '../widgets/lap_graph.dart';
import '../widgets/time_chart.dart';

/// The columns of a session's lap graphs: every lap raced, whether or not it
/// counts. A gap where a slow lap was would say it never happened; the
/// averages beside the graph use the clean ones only.
class LapColumns {
  LapColumns(this.facts) : laps = facts.chartedLaps;

  final List<StoredLap> laps;
  final ScoreFacts facts;

  List<int?> get timesMs => <int?>[
    for (final StoredLap lap in laps) lap.durationMs,
  ];

  List<TimeChartPoint> get points => <TimeChartPoint>[
    for (final StoredLap lap in laps)
      (ms: lap.durationMs!, label: '${lap.lapNumber}'),
  ];

  /// The quickest lap that counts, which is where a page opens.
  int get best {
    final int? number = facts.bestLapNumber;
    final int i = laps.indexWhere((StoredLap l) => l.lapNumber == number);
    return i < 0 ? 0 : i;
  }

  /// One standard deviation either side of the clean laps' mean.
  (double, double)? get band {
    final double? mean = facts.meanMs;
    final double? spread = facts.spreadMs;
    return mean == null || spread == null || spread == 0
        ? null
        : (mean - spread, mean + spread);
  }

  /// The fitted line between the first and last clean laps. Null unless it
  /// agrees with [score].
  LapGraphTrend? trend(double? score) {
    final double? slope = facts.slopeMsPerLap;
    final double? intercept = facts.interceptMs;
    if (slope == null || intercept == null || !facts.trendMatches(score)) {
      return null;
    }
    int column(StoredLap lap) =>
        laps.indexWhere((StoredLap l) => l.lapNumber == lap.lapNumber);
    return (
      fromIndex: column(facts.racingLaps.first),
      fromMs: intercept,
      toIndex: column(facts.racingLaps.last),
      toMs: intercept + slope * (facts.racingLaps.length - 1),
    );
  }

  /// One sector's times in the same columns.
  List<int?> sector(Map<int, int> byLap) => <int?>[
    for (final StoredLap lap in laps) byLap[lap.lapNumber],
  ];
}
