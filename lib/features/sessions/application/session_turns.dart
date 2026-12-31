import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';
import 'driving_line.dart';
import 'lap_trace.dart';
import 'turn_pass.dart';

/// What one turn usually costs, against the quickest pass through it that day.
@immutable
class TurnLoss {
  const TurnLoss({
    required this.stretch,
    required this.lossMs,
    required this.quickestLap,
    required this.usualLap,
    this.quickest,
    this.usual,
    this.passes,
  });

  final TurnStretch stretch;

  /// What [usualLap] took here, less what [quickestLap] did.
  final double lossMs;

  final int quickestLap;

  /// The lap whose time here is nearest the middle one: a real pass to show
  /// against the quickest.
  final int usualLap;

  /// What Perseus measured of those two laps here. Null when it did not.
  final ApiLapCorner? quickest;
  final ApiLapCorner? usual;

  /// Those two laps side by side. Null when either was not seen throughout.
  final TurnPasses? passes;

  int get number => stretch.number;

  /// Seconds as shown. Rounded once, straight from the time, so it matches the
  /// parts in [TurnPasses.lost].
  String get lostLabel => ((lossMs / 10).round() / 100).toStringAsFixed(2);
}

/// Time lost in every turn across a session.
@immutable
class SessionTurns {
  const SessionTurns({
    required this.line,
    required this.turns,
    required this.isCoarse,
  });

  /// [traces] are the clean laps', by lap number. Null when the layout has no
  /// turns, or too few laps were seen going through any of them.
  static SessionTurns? of({
    required DrivingLine line,
    required Map<int, LapTrace> traces,
    required List<ApiLapCorner> corners,
  }) {
    final List<TurnLoss> turns = <TurnLoss>[
      for (final TurnStretch stretch in line.turns)
        ?_lossIn(stretch, traces, corners),
    ];
    if (turns.isEmpty) return null;
    return SessionTurns(
      line: line,
      turns: turns,
      isCoarse:
          median(<double>[
            for (final LapTrace t in traces.values) t.fixIntervalS,
          ]) >
          _coarseFixS,
    );
  }

  static TurnLoss? _lossIn(
    TurnStretch stretch,
    Map<int, LapTrace> traces,
    List<ApiLapCorner> corners,
  ) {
    final List<(int lap, double ms)> times = <(int, double)>[
      for (final MapEntry<int, LapTrace> lap in traces.entries)
        if (lap.value.msBetween(stretch.startM, stretch.endM)
            case final double ms)
          (lap.key, ms),
    ]..sort(((int, double) a, (int, double) b) => a.$2.compareTo(b.$2));
    if (times.length < fewestLaps) return null;
    final double usualMs = median(<double>[
      for (final (int, double) t in times) t.$2,
    ]);
    final (int lap, double ms) quickest = times.first;
    final (int usual, double typicalMs) = times
        .skip(1)
        .reduce(
          ((int, double) a, (int, double) b) =>
              (b.$2 - usualMs).abs() < (a.$2 - usualMs).abs() ? b : a,
        );
    ApiLapCorner? measured(int lap) => corners
        .where(
          (ApiLapCorner c) =>
              c.lapNumber == lap && c.cornerIndex == stretch.number - 1,
        )
        .firstOrNull;
    return TurnLoss(
      stretch: stretch,
      lossMs: typicalMs - quickest.$2,
      quickestLap: quickest.$1,
      usualLap: usual,
      quickest: measured(quickest.$1),
      usual: measured(usual),
      passes: TurnPasses.of(
        stretch: stretch,
        usual: traces[usual]!,
        quickest: traces[quickest.$1]!,
      ),
    );
  }

  /// With two laps, the middle one is an average of the only two driven.
  static const int fewestLaps = 3;

  /// Phones give a fix a second, which is a tenth out in a single turn. Every
  /// receiver made for timing is well inside this.
  static const double _coarseFixS = 0.5;

  final DrivingLine line;

  /// In track order. A turn too few laps were seen in is left out.
  final List<TurnLoss> turns;

  /// The position was too sparse to say what a single turn cost.
  final bool isCoarse;

  /// Biggest loss first.
  List<TurnLoss> get costliest =>
      <TurnLoss>[...turns]
        ..sort((TurnLoss a, TurnLoss b) => b.lossMs.compareTo(a.lossMs));
}

/// The middle value, or halfway between the middle two.
double median(List<double> values) {
  final List<double> sorted = <double>[...values]..sort();
  final int half = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[half]
      : (sorted[half - 1] + sorted[half]) / 2;
}
