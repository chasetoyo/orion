import 'package:flutter/foundation.dart';

/// A lap or sector time, stored in whole milliseconds because that is what the
/// API stores (`duration_ms`, `best_lap_ms`, `avg_lap_ms` are all `int`).
///
/// Unlike [Height] and [Weight] there is no unit system to resolve — a lap time
/// reads the same everywhere — so this carries no [UnitSystem] parameter.
@immutable
class LapTime implements Comparable<LapTime> {
  const LapTime.fromMilliseconds(this.milliseconds);

  const LapTime.zero() : milliseconds = 0;

  static const int _msPerSecond = 1000;
  static const int _msPerMinute = 60 * _msPerSecond;

  final int milliseconds;

  Duration get duration => Duration(milliseconds: milliseconds);

  int get minutes => milliseconds ~/ _msPerMinute;

  /// Seconds within the minute, 0–59.
  int get seconds => (milliseconds % _msPerMinute) ~/ _msPerSecond;

  int get thousandths => milliseconds % _msPerSecond;

  /// Kart laps and sector times run under a minute, and "0:45.231" reads worse
  /// than "45.231" for both.
  bool get isUnderMinute => milliseconds.abs() < _msPerMinute;

  /// Signed difference, for deltas against a best or optimal lap.
  int differenceTo(LapTime other) => milliseconds - other.milliseconds;

  @override
  int compareTo(LapTime other) => milliseconds.compareTo(other.milliseconds);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LapTime && other.milliseconds == milliseconds;

  @override
  int get hashCode => milliseconds;

  @override
  String toString() => 'LapTime(${milliseconds}ms)';
}
