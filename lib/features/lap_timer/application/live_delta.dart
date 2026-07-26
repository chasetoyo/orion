import '../../../core/units/geo_point.dart';

/// How far round the lap the car has got, and when it got there.
///
/// Built up fix by fix during a lap, then kept as the reference the next lap
/// is measured against. Distance is what's indexed, not time: two laps take
/// different lines through the same corner, and matching on distance travelled
/// is what makes "am I ahead of my last lap right now" answerable at all. It
/// is the same reasoning `LapAnalysis` documents for mini-sectors, applied
/// live instead of after the fact.
class LapTrace {
  LapTrace();

  final List<double> _distances = <double>[0];
  final List<Duration> _times = <Duration>[Duration.zero];

  GeoPoint? _last;
  double _total = 0;

  /// Metres covered so far.
  double get distanceMetres => _total;

  /// How many points the trace holds. A trace with fewer than two describes
  /// nothing and cannot answer [timeAtDistance].
  int get length => _distances.length;

  bool get isUsable => _distances.length >= 2;

  /// The lap's total elapsed time, once it has finished.
  Duration get elapsed => _times.last;

  /// Extends the trace. [elapsed] is measured from the start of this lap.
  void add(GeoPoint position, Duration elapsed) {
    final GeoPoint? previous = _last;
    _last = position;

    if (previous == null) {
      // The first point anchors the trace at zero distance. Its own elapsed
      // time is not necessarily zero — a lap starts at an interpolated line
      // crossing, and the first fix after it arrives some milliseconds later.
      _times[0] = elapsed;
      return;
    }

    _total += haversineBetween(previous, position).metres;
    _distances.add(_total);
    _times.add(elapsed);
  }

  /// When this lap reached [metres], interpolated between the two recorded
  /// points that straddle it.
  ///
  /// Past the end of the trace the final time is returned rather than null:
  /// running wider than the reference lap means you are genuinely behind
  /// where it had finished, and a delta that stops updating there would hide
  /// exactly the moment worth seeing.
  Duration? timeAtDistance(double metres) {
    if (!isUsable) return null;
    if (metres <= _distances.first) return _times.first;
    if (metres >= _distances.last) return _times.last;

    int low = 0;
    int high = _distances.length - 1;
    while (low + 1 < high) {
      final int mid = (low + high) ~/ 2;
      if (_distances[mid] <= metres) {
        low = mid;
      } else {
        high = mid;
      }
    }

    final double span = _distances[high] - _distances[low];
    if (span <= 0) return _times[low];

    final double fraction = (metres - _distances[low]) / span;
    final int spanMicros =
        _times[high].inMicroseconds - _times[low].inMicroseconds;
    return Duration(
      microseconds:
          _times[low].inMicroseconds + (spanMicros * fraction).round(),
    );
  }
}

/// The live gap between the lap in progress and the reference lap, at the
/// point the car has currently reached.
///
/// Negative is ahead. Null when there is nothing honest to compare against —
/// no reference lap yet, or the current lap has not moved far enough to place
/// itself on the reference. The screen shows a neutral state rather than a
/// zero, because a confident "+0.00" on the out-lap is a lie.
Duration? liveDelta({required LapTrace? reference, required LapTrace current}) {
  if (reference == null || !reference.isUsable || !current.isUsable) {
    return null;
  }

  final Duration? referenceTime = reference.timeAtDistance(
    current.distanceMetres,
  );
  if (referenceTime == null) return null;

  return current.elapsed - referenceTime;
}
