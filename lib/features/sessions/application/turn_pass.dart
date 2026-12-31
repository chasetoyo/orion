import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../services/api/models/session_analysis.dart';
import 'driving_line.dart';
import 'lap_trace.dart';

/// Slowing for a turn, round its slowest point, and away from it.
enum TurnPart { entry, middle, exit }

/// What the quickest pass did that the usual one did not. In the order a car
/// meets them.
enum PassGain {
  fasterIn,
  brakesLater,
  brakesEarlier,
  fasterMiddle,
  soonerOnPower,
  fasterOut,
}

/// A usual pass through one turn beside the quickest, metre by metre.
@immutable
class TurnPasses {
  const TurnPasses._({
    required this.stretch,
    required this.usual,
    required this.quickest,
    required this.middleFromM,
    required this.middleToM,
    required this.lost,
  });

  /// Null when either lap was not seen the whole way through.
  static TurnPasses? of({
    required TurnStretch stretch,
    required LapTrace usual,
    required LapTrace quickest,
  }) {
    final List<(double, double)>? path = _speeds(quickest, stretch);
    if (path == null || _speeds(usual, stretch) == null) return null;
    final int slowest = _slowest(path);
    final double least = path[slowest].$2;

    // The middle is where the car is near its slowest: within a quarter of
    // the speed it sheds coming in, and of the speed it gains going out.
    int from = slowest;
    final double shed = path.first.$2 - least;
    while (from > 0 && path[from].$2 - least < shed * _middleShare) {
      from--;
    }
    int to = slowest;
    final double gained = path.last.$2 - least;
    while (to < path.length - 1 &&
        path[to].$2 - least < gained * _middleShare) {
      to++;
    }

    // Rounded as running totals, so the parts add up to the turn as printed.
    int? behindAt(double atM) {
      final double? own = usual.msBetween(stretch.startM, atM);
      final double? best = quickest.msBetween(stretch.startM, atM);
      return own == null || best == null ? null : ((own - best) / 10).round();
    }

    final int? entry = behindAt(path[from].$1);
    final int? middle = behindAt(path[to].$1);
    final int? exit = behindAt(stretch.endM);
    if (entry == null || middle == null || exit == null) return null;
    return TurnPasses._(
      stretch: stretch,
      usual: usual,
      quickest: quickest,
      middleFromM: path[from].$1,
      middleToM: path[to].$1,
      lost: <TurnPart, int>{
        TurnPart.entry: entry,
        TurnPart.middle: middle - entry,
        TurnPart.exit: exit - middle,
      },
    );
  }

  static const double _middleShare = 0.25;
  static const double _stepM = 2;

  /// Clear of the wobble in a car holding its speed.
  static const double _pickedUpMph = 2;

  final TurnStretch stretch;
  final LapTrace usual;
  final LapTrace quickest;
  final double middleFromM;
  final double middleToM;

  /// Hundredths of a second the usual pass lost in each part. Below zero where
  /// it was the quicker one.
  final Map<TurnPart, int> lost;

  /// Where the most went. Null when nothing was lost.
  TurnPart? get worst {
    TurnPart? worst;
    for (final TurnPart part in TurnPart.values) {
      if (lost[part]! > (worst == null ? 0 : lost[worst]!)) worst = part;
    }
    return worst;
  }

  /// Speed by metre through the turn. Never empty.
  List<(double, double)> speedsOf(LapTrace lap) => _speeds(lap, stretch)!;

  /// How many metres sooner the quickest pass was gaining speed again. Null
  /// when either never did before the turn ended.
  double? get soonerOnPowerM {
    final double? own = _pickUp(usual);
    final double? best = _pickUp(quickest);
    return own == null || best == null ? null : own - best;
  }

  double? _pickUp(LapTrace lap) {
    final List<(double, double)> path = speedsOf(lap);
    final int slowest = _slowest(path);
    for (final (double atM, double mph) in path.skip(slowest)) {
      if (mph >= path[slowest].$2 + _pickedUpMph) return atM;
    }
    return null;
  }

  static int _slowest(List<(double, double)> path) {
    int slowest = 0;
    for (int i = 1; i < path.length; i++) {
      if (path[i].$2 < path[slowest].$2) slowest = i;
    }
    return slowest;
  }

  static List<(double, double)>? _speeds(LapTrace lap, TurnStretch stretch) {
    final double length = stretch.endM - stretch.startM;
    final int steps = math.max(1, (length / _stepM).round());
    final List<(double, double)> path = <(double, double)>[];
    for (int i = 0; i <= steps; i++) {
      final double atM = i == steps
          ? stretch.endM
          : stretch.startM + length * i / steps;
      final double? mph = lap.mphAt(atM);
      if (mph == null) return null;
      path.add((atM, mph));
    }
    return path;
  }
}

/// How many metres before the quickest pass's slowest point [corner] began to
/// brake. Null when it never did, or was not measured.
///
/// Both passes are measured from the one point. Perseus gives each from its
/// own slowest, and two that braked in the same place would read differently.
double? brakesBeforeM(ApiLapCorner? corner, {required ApiLapCorner? quickest}) {
  final double? before = corner?.brakePointM;
  final double? own = corner?.apexDistanceM;
  final double? from = quickest?.apexDistanceM;
  if (before == null || own == null || from == null) return before;
  return math.max(0, from - own + before);
}

/// The one or two of [found] that best explain time lost in [worst], in the
/// order the car meets them.
List<PassGain> gainsFor(TurnPart worst, Set<PassGain> found) {
  final List<PassGain> telling = switch (worst) {
    TurnPart.entry => const <PassGain>[
      PassGain.brakesLater,
      PassGain.fasterIn,
      PassGain.fasterMiddle,
    ],
    TurnPart.middle => const <PassGain>[
      PassGain.fasterMiddle,
      PassGain.soonerOnPower,
      PassGain.brakesLater,
      PassGain.brakesEarlier,
      PassGain.fasterOut,
    ],
    TurnPart.exit => const <PassGain>[
      PassGain.soonerOnPower,
      PassGain.fasterOut,
      PassGain.fasterMiddle,
      PassGain.brakesEarlier,
    ],
  };
  return telling.where(found.contains).take(2).toList()
    ..sort((PassGain a, PassGain b) => a.index.compareTo(b.index));
}
