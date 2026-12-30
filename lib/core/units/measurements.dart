import 'package:flutter/foundation.dart';

/// Which set of units to show a value in.
///
/// One preference governs speed and distance together. Conversion happens at
/// the edges.
enum UnitSystem { imperial, metric }

/// A distance, stored in metres.
///
/// Serves both "how far away is this circuit" (miles or kilometres) and "how
/// long is this lap" (feet or metres) — same quantity, different presentation,
/// chosen by the call site rather than by the value.
@immutable
class Distance implements Comparable<Distance> {
  const Distance.fromMetres(this.metres);

  const Distance.fromKilometres(double kilometres)
    : metres = kilometres * _metresPerKilometre;

  const Distance.fromMiles(double miles) : metres = miles * _metresPerMile;

  static const double _metresPerKilometre = 1000;
  static const double _metresPerMile = 1609.344;
  static const double _metresPerFoot = 0.3048;

  final double metres;

  double get kilometres => metres / _metresPerKilometre;

  double get miles => metres / _metresPerMile;

  double get feet => metres / _metresPerFoot;

  int get wholeMetres => metres.round();

  int get wholeFeet => feet.round();

  @override
  int compareTo(Distance other) => metres.compareTo(other.metres);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Distance && (other.metres - metres).abs() < 0.01;

  @override
  int get hashCode => (metres * 100).round();

  @override
  String toString() => 'Distance(${metres.toStringAsFixed(1)}m)';
}

/// A speed, stored in mph because that is what the API stores — Perseus never
/// sends km/h or m/s, so mph is the canonical unit here rather than metric,
/// unlike every other measurement in this file.
@immutable
class Speed implements Comparable<Speed> {
  const Speed.fromMph(this.mph);

  static const double _kphPerMph = 1.609344;

  final double mph;

  double get kph => mph * _kphPerMph;

  double get metresPerSecond => kph / 3.6;

  int get wholeMph => mph.round();

  int get wholeKph => kph.round();

  @override
  int compareTo(Speed other) => mph.compareTo(other.mph);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Speed && (other.mph - mph).abs() < 0.01;

  @override
  int get hashCode => (mph * 100).round();

  @override
  String toString() => 'Speed(${mph.toStringAsFixed(1)}mph)';
}

/// What the date spinners offer, and the arithmetic for mapping a value to a
/// wheel index and back.
abstract final class MeasurementRanges {
  static const List<int> months = <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];

  /// Day count for a month, so 31 February can't be selected.
  static int daysInMonth(int year, int month) {
    // Day zero of the next month is the last day of this one.
    return DateTime(year, month + 1, 0).day;
  }

  static List<int> days(int year, int month) => <int>[
    for (int d = 1; d <= daysInMonth(year, month); d++) d,
  ];

  /// The index of the entry closest to [value], so a value outside the offered
  /// range still lands the wheel somewhere sensible instead of at zero.
  static int indexOfNearest(List<int> values, int value) {
    if (values.isEmpty) return 0;
    int best = 0;
    int bestDistance = (values.first - value).abs();
    for (int i = 1; i < values.length; i++) {
      final int distance = (values[i] - value).abs();
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }
}
