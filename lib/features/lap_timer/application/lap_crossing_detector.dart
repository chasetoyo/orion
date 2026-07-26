import '../../../core/units/geo_geometry.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';
import '../../../services/api/models/track_geometry.dart';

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

  /// Offers the next fix. Returns the interpolated crossing instant when this
  /// fix completes a valid crossing, otherwise null.
  ///
  /// Every fix should be offered, including ones that will be rejected: the
  /// rejected ones still advance the "previous position" that the next
  /// crossing is measured from.
  DateTime? offer(PositionFix fix) {
    final PositionFix? previous = _previous;
    _previous = fix;

    if (previous == null) return null;

    // Out-of-order or duplicate delivery. Comparing against the previous fix
    // rather than wall-clock time, because a replayed cached fix is stale
    // relative to the trace even though it just arrived.
    if (!fix.timestamp.isAfter(previous.timestamp)) return null;

    if (!fix.isAccurateWithin(maximumAccuracy)) return null;

    final double? speed = fix.speedMph;
    if (speed != null && speed < minimumSpeedMph) return null;

    final SegmentCrossing? crossing = segmentCrossing(
      a: previous.position,
      b: fix.position,
      c: startLine.a,
      d: startLine.b,
    );
    if (crossing == null) return null;

    final DateTime instant = _interpolate(
      previous.timestamp,
      fix.timestamp,
      crossing.fraction,
    );

    final DateTime? last = _lastCrossing;
    if (last != null && instant.difference(last) < minimumLapInterval) {
      return null;
    }

    final int? expected = _expectedSide;
    if (expected != null && crossing.side != expected) return null;

    _expectedSide ??= crossing.side;
    _lastCrossing = instant;
    return instant;
  }

  /// Forgets the trace so far, keeping the configured thresholds.
  void reset() {
    _previous = null;
    _lastCrossing = null;
    _expectedSide = null;
  }

  static DateTime _interpolate(DateTime from, DateTime to, double fraction) {
    final int spanMicros = to.difference(from).inMicroseconds;
    return from.add(Duration(microseconds: (spanMicros * fraction).round()));
  }
}
