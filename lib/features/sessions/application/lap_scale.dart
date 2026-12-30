import 'dart:math' as math;

/// The slowest of [times] a lap graph's scale stretches to reach.
///
/// One lap spent behind a safety car would otherwise flatten a season of real
/// ones into a line. Anything past the usual outlier fence is pinned to the
/// foot of the plot instead, and still reads out its own time.
int slowestInScale(List<int> times) {
  final List<int> sorted = <int>[...times]..sort();
  if (sorted.length < 3) return sorted.last;
  // Quartiles of a handful of laps say nothing about which is the odd one, but
  // a lap spent in the pits is minutes off the middle one, not seconds.
  if (sorted.length < 8) {
    final int middle = sorted[(sorted.length - 1) ~/ 2];
    final int fence = middle + math.max((middle - sorted.first) * 3, 8000);
    return sorted.lastWhere((int ms) => ms <= fence);
  }
  final int q1 = sorted[sorted.length ~/ 4];
  final int q3 = sorted[sorted.length * 3 ~/ 4];
  // Floored, so near-identical laps don't push an ordinary one off.
  final double fence = q3 + math.max((q3 - q1) * 1.5, 3000);
  return sorted.lastWhere((int ms) => ms <= fence);
}

/// How much of a plot the laps in scale take when one is pinned under them.
/// The rest keeps the pinned one from reading as level with the slowest.
const double inScaleShare = 0.85;
