import 'package:flutter/foundation.dart';

import '../../../core/units/geo_geometry.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';
import '../../../services/api/models/track_geometry.dart';

/// What [LapCrossingDetector.offer] made of a fix.
///
/// Every rejection the detector can make is named here, because "the line went
/// by and the clock didn't move" is otherwise indistinguishable from a bug.
/// Each value is one `return` inside [LapCrossingDetector.offer].
enum LapCrossingOutcome {
  /// The line was crossed and the lap closed.
  crossed,

  /// Nothing to draw a segment from yet.
  firstFix,

  /// Stamped at or before the previous fix — a replayed or duplicated
  /// delivery.
  outOfOrder,

  /// Accuracy radius wider than the line is long.
  inaccurate,

  /// Below the minimum speed: parked, or being pushed.
  tooSlow,

  /// The segment between the two fixes doesn't meet the line. The ordinary
  /// answer, everywhere on the circuit that isn't start/finish.
  noIntersection,

  /// Crossed, but inside the minimum lap interval of the last one.
  tooSoon,

  /// Crossed from the opposite side to the first accepted crossing.
  wrongWay,
}

/// The detector's account of a single fix — debug scaffolding for the lap
/// timer, and the only way to tell the rejections apart from outside.
@immutable
class LapCrossingReport {
  const LapCrossingReport({
    required this.outcome,
    required this.distanceToLine,
    required this.at,
    this.speedMph,
    this.accuracyM,
  });

  final LapCrossingOutcome outcome;

  /// How far the fix was from the start line, measured to the segment rather
  /// than to its midpoint.
  final Distance distanceToLine;

  /// The fix's own timestamp, not the moment this was produced.
  final DateTime at;

  final double? speedMph;
  final double? accuracyM;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LapCrossingReport &&
          other.outcome == outcome &&
          other.distanceToLine == distanceToLine &&
          other.at == at &&
          other.speedMph == speedMph &&
          other.accuracyM == accuracyM;

  @override
  int get hashCode =>
      Object.hash(outcome, distanceToLine, at, speedMph, accuracyM);

  @override
  String toString() =>
      '${outcome.name} at ${distanceToLine.metres.toStringAsFixed(1)} m, '
      '${speedMph?.toStringAsFixed(1) ?? '?'} mph, '
      '±${accuracyM?.toStringAsFixed(1) ?? '?'} m';
}

/// Decides when the car crossed the start/finish line, and exactly when.
///
/// Stateful on purpose — the rules that make this trustworthy are all about
/// what happened before. It is fed consecutive fixes and answers with the
/// interpolated instant of a crossing, or null.
///
/// **Precision, stated plainly.** The crossing instant is interpolated
/// linearly between the two fixes that straddle the line. At 1 Hz — what an
/// internal phone receiver delivers — a car at 100 mph covers 45 m between
/// fixes, and the interpolation is good to roughly a tenth of a second across
/// a start/finish straight. At 10 Hz from an external receiver it is good to a
/// few hundredths. This is not transponder timing and nothing built on it
/// should imply that it is.
class LapCrossingDetector {
  LapCrossingDetector({
    required this.startLine,
    this.minimumLapInterval = defaultMinimumLapInterval,
    this.minimumSpeedMph = defaultMinimumSpeedMph,
    this.maximumAccuracy = defaultMaximumAccuracy,
  });

  /// Shorter than any real lap on any real circuit, and far longer than the
  /// window in which GPS jitter can bounce a stationary car back and forth
  /// across the line. Rejecting inside this is what stops one lap being
  /// counted as three.
  static const Duration defaultMinimumLapInterval = Duration(seconds: 10);

  /// Perseus uses the same threshold to decide a car is on track at all, so
  /// matching it keeps client and server agreeing about what counts as
  /// driving. It also disposes of the common false positive: a car parked on
  /// the grid, drifting across the line on GPS noise alone.
  static const double defaultMinimumSpeedMph = 15;

  /// A start/finish line is around 25 m across. A fix with a larger error
  /// than this cannot say which side of it the car is on, so it is excluded
  /// from detection — but never from recording, since the trace is still the
  /// best account of where the car went.
  static const Distance defaultMaximumAccuracy = Distance.fromMetres(25);

  final GeoSegment startLine;
  final Duration minimumLapInterval;
  final double minimumSpeedMph;
  final Distance maximumAccuracy;

  PositionFix? _previous;
  DateTime? _lastCrossing;
  LapCrossingReport? _lastReport;
  int _crossingCount = 0;

  /// The direction of the first accepted crossing, which every later one must
  /// match.
  ///
  /// Self-calibrating rather than read from the track's geometry: nothing in
  /// the stored layout reliably says which way round a circuit runs, and the
  /// direction the driver actually went is the only definition that matters
  /// for the session in front of them.
  int? _expectedSide;

  /// The instant the last accepted crossing happened, for a caller that needs
  /// to reason about lap boundaries after the fact.
  DateTime? get lastCrossing => _lastCrossing;

  /// What the detector made of the most recent fix, or null before any.
  ///
  /// Exists so the timer can say *why* it isn't counting a lap. Nothing in the
  /// timing path reads it — the answer to "did the car cross" is [offer]'s
  /// return value, and this is the commentary on it.
  LapCrossingReport? get lastReport => _lastReport;

  /// Crossings accepted since the last [reset].
  int get crossingCount => _crossingCount;

  /// Offers the next fix. Returns the interpolated crossing instant when this
  /// fix completes a valid crossing, otherwise null.
  ///
  /// Every fix should be offered, including ones that will be rejected: the
  /// rejected ones still advance the "previous position" that the next
  /// crossing is measured from.
  DateTime? offer(PositionFix fix) {
    final PositionFix? previous = _previous;
    _previous = fix;

    final ({DateTime? crossing, LapCrossingOutcome outcome}) verdict = _detect(
      previous,
      fix,
    );
    if (verdict.crossing != null) _crossingCount++;

    _lastReport = LapCrossingReport(
      outcome: verdict.outcome,
      distanceToLine: distanceToSegment(
        point: fix.position,
        a: startLine.a,
        b: startLine.b,
      ),
      at: fix.timestamp,
      speedMph: fix.speedMph,
      accuracyM: fix.accuracyM,
    );

    return verdict.crossing;
  }

  /// The decision itself, split out so that every rejection can name itself on
  /// the way out rather than returning an anonymous null.
  ({DateTime? crossing, LapCrossingOutcome outcome}) _detect(
    PositionFix? previous,
    PositionFix fix,
  ) {
    if (previous == null) {
      return (crossing: null, outcome: LapCrossingOutcome.firstFix);
    }

    // Out-of-order or duplicate delivery. Comparing against the previous fix
    // rather than wall-clock time, because a replayed cached fix is stale
    // relative to the trace even though it just arrived.
    if (!fix.timestamp.isAfter(previous.timestamp)) {
      return (crossing: null, outcome: LapCrossingOutcome.outOfOrder);
    }

    if (!fix.isAccurateWithin(maximumAccuracy)) {
      return (crossing: null, outcome: LapCrossingOutcome.inaccurate);
    }

    final double? speed = fix.speedMph;
    if (speed != null && speed < minimumSpeedMph) {
      return (crossing: null, outcome: LapCrossingOutcome.tooSlow);
    }

    final SegmentCrossing? crossing = segmentCrossing(
      a: previous.position,
      b: fix.position,
      c: startLine.a,
      d: startLine.b,
    );
    if (crossing == null) {
      return (crossing: null, outcome: LapCrossingOutcome.noIntersection);
    }

    final DateTime instant = _interpolate(
      previous.timestamp,
      fix.timestamp,
      crossing.fraction,
    );

    final DateTime? last = _lastCrossing;
    if (last != null && instant.difference(last) < minimumLapInterval) {
      return (crossing: null, outcome: LapCrossingOutcome.tooSoon);
    }

    final int? expected = _expectedSide;
    if (expected != null && crossing.side != expected) {
      return (crossing: null, outcome: LapCrossingOutcome.wrongWay);
    }

    _expectedSide ??= crossing.side;
    _lastCrossing = instant;
    return (crossing: instant, outcome: LapCrossingOutcome.crossed);
  }

  /// Forgets the trace so far, keeping the configured thresholds.
  void reset() {
    _previous = null;
    _lastCrossing = null;
    _expectedSide = null;
    _lastReport = null;
    _crossingCount = 0;
  }

  static DateTime _interpolate(DateTime from, DateTime to, double fraction) {
    final int spanMicros = to.difference(from).inMicroseconds;
    return from.add(Duration(microseconds: (spanMicros * fraction).round()));
  }
}
