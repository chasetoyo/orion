import 'package:flutter/foundation.dart';

import '../../../core/units/geo_geometry.dart';
import '../../../core/units/geo_point.dart';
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
    this.previousDistanceToLine,
    this.stride,
    this.interval,
    this.crossingPoint,
    this.crossedAt,
    this.speedMph,
    this.accuracyM,
  });

  final LapCrossingOutcome outcome;

  /// How far the fix was from the start line, measured to the segment rather
  /// than to its midpoint.
  final Distance distanceToLine;

  /// The fix's own timestamp, not the moment this was produced — and **not**
  /// the moment of the crossing, which is [crossedAt]. The two differ by up to
  /// a whole sample interval, which is the better part of a second on a phone
  /// receiver and precisely the sort of gap that gets mistaken for a start
  /// line in the wrong place.
  final DateTime at;

  /// The same measurement for the fix before it, so the pair brackets the line
  /// rather than reporting one side of it.
  final Distance? previousDistanceToLine;

  /// Ground covered since the previous fix.
  ///
  /// The honest resolution limit on where the line was crossed: the car was
  /// somewhere in this gap and the receiver never said where. At 1 Hz and
  /// 60 mph it is 27 m, which is longer than most start lines are wide.
  final Distance? stride;

  /// Time between the two fixes, the other half of [stride].
  final Duration? interval;

  /// Where the trace met the line, interpolated the same way the instant is.
  ///
  /// Non-null only on [LapCrossingOutcome.crossed]. Worth having in the log:
  /// dropped into a map it says where the stored line actually lies on the
  /// ground, which is a different question from where the driver meant to put
  /// it.
  final GeoPoint? crossingPoint;

  /// The interpolated instant of the crossing — the value [offer] returned, and
  /// the one the lap clock actually starts from. Non-null only on
  /// [LapCrossingOutcome.crossed].
  final DateTime? crossedAt;

  final double? speedMph;
  final double? accuracyM;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LapCrossingReport &&
          other.outcome == outcome &&
          other.distanceToLine == distanceToLine &&
          other.at == at &&
          other.previousDistanceToLine == previousDistanceToLine &&
          other.stride == stride &&
          other.interval == interval &&
          other.crossingPoint == crossingPoint &&
          other.crossedAt == crossedAt &&
          other.speedMph == speedMph &&
          other.accuracyM == accuracyM;

  @override
  int get hashCode => Object.hash(
    outcome,
    distanceToLine,
    at,
    previousDistanceToLine,
    stride,
    interval,
    crossingPoint,
    crossedAt,
    speedMph,
    accuracyM,
  );

  @override
  String toString() =>
      '${outcome.name} at ${distanceToLine.metres.toStringAsFixed(1)} m, '
      '${speedMph?.toStringAsFixed(1) ?? '?'} mph, '
      '±${accuracyM?.toStringAsFixed(1) ?? '?'} m';
}

/// What [LapCrossingDetector._detect] concluded: the crossing instant and the
/// point it happened at, or nulls and the reason why not.
typedef _Verdict = ({
  DateTime? crossing,
  GeoPoint? at,
  LapCrossingOutcome outcome,
});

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
  LapCrossingReport? _lastAcceptedReport;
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

  /// The report from the last accepted crossing, which outlives the single fix
  /// [lastReport] describes. Where the line actually was, kept around long
  /// enough to read.
  LapCrossingReport? get lastAcceptedReport => _lastAcceptedReport;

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

    final _Verdict verdict = _detect(previous, fix);
    if (verdict.crossing != null) _crossingCount++;

    _lastReport = LapCrossingReport(
      outcome: verdict.outcome,
      distanceToLine: _distanceToLine(fix.position),
      at: fix.timestamp,
      previousDistanceToLine: previous == null
          ? null
          : _distanceToLine(previous.position),
      stride: previous == null
          ? null
          : haversineBetween(previous.position, fix.position),
      interval: previous == null
          ? null
          : fix.timestamp.difference(previous.timestamp),
      crossingPoint: verdict.at,
      crossedAt: verdict.crossing,
      speedMph: fix.speedMph,
      accuracyM: fix.accuracyM,
    );
    if (verdict.crossing != null) _lastAcceptedReport = _lastReport;

    return verdict.crossing;
  }

  Distance _distanceToLine(GeoPoint point) =>
      distanceToSegment(point: point, a: startLine.a, b: startLine.b);

  /// The decision itself, split out so that every rejection can name itself on
  /// the way out rather than returning an anonymous null.
  _Verdict _detect(PositionFix? previous, PositionFix fix) {
    if (previous == null) return _rejected(LapCrossingOutcome.firstFix);

    // Out-of-order or duplicate delivery. Comparing against the previous fix
    // rather than wall-clock time, because a replayed cached fix is stale
    // relative to the trace even though it just arrived.
    if (!fix.timestamp.isAfter(previous.timestamp)) {
      return _rejected(LapCrossingOutcome.outOfOrder);
    }

    if (!fix.isAccurateWithin(maximumAccuracy)) {
      return _rejected(LapCrossingOutcome.inaccurate);
    }

    final double? speed = fix.speedMph;
    if (speed != null && speed < minimumSpeedMph) {
      return _rejected(LapCrossingOutcome.tooSlow);
    }

    final SegmentCrossing? crossing = segmentCrossing(
      a: previous.position,
      b: fix.position,
      c: startLine.a,
      d: startLine.b,
    );
    if (crossing == null) return _rejected(LapCrossingOutcome.noIntersection);

    final DateTime instant = _interpolate(
      previous.timestamp,
      fix.timestamp,
      crossing.fraction,
    );

    final DateTime? last = _lastCrossing;
    if (last != null && instant.difference(last) < minimumLapInterval) {
      return _rejected(LapCrossingOutcome.tooSoon);
    }

    final int? expected = _expectedSide;
    if (expected != null && crossing.side != expected) {
      return _rejected(LapCrossingOutcome.wrongWay);
    }

    _expectedSide ??= crossing.side;
    _lastCrossing = instant;
    return (
      crossing: instant,
      // The same fraction the instant came from, so the point and the time
      // describe one event rather than two nearby ones.
      at: _lerp(previous.position, fix.position, crossing.fraction),
      outcome: LapCrossingOutcome.crossed,
    );
  }

  static _Verdict _rejected(LapCrossingOutcome outcome) =>
      (crossing: null, at: null, outcome: outcome);

  /// Straight-line interpolation in degrees, which is the space
  /// [segmentCrossing] computed the fraction in. Projecting first would put
  /// the point somewhere the fraction never referred to.
  static GeoPoint _lerp(GeoPoint from, GeoPoint to, double fraction) {
    return GeoPoint(
      latitude: from.latitude + (to.latitude - from.latitude) * fraction,
      longitude: from.longitude + (to.longitude - from.longitude) * fraction,
    );
  }

  /// Stops the next fix being joined to the last one.
  ///
  /// For a receiver that went away and came back. The straight line between
  /// those two fixes is not where the car went, and a crossing found on it is
  /// a lap time nobody drove. Missing a crossing only makes a lap long.
  void breakTrace() => _previous = null;

  /// Forgets the trace so far, keeping the configured thresholds.
  void reset() {
    _previous = null;
    _lastCrossing = null;
    _expectedSide = null;
    _lastReport = null;
    _lastAcceptedReport = null;
    _crossingCount = 0;
  }

  static DateTime _interpolate(DateTime from, DateTime to, double fraction) {
    final int spanMicros = to.difference(from).inMicroseconds;
    return from.add(Duration(microseconds: (spanMicros * fraction).round()));
  }
}
