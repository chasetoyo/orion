import 'package:flutter/foundation.dart';

/// Which set of units to show a value in.
///
/// One preference governs speed, height and weight together — a driver who
/// thinks in mph thinks in feet and pounds too. The canonical stored values are
/// always metric, matching the API, and conversion happens at the edges.
enum UnitSystem { imperial, metric }

/// A height, stored in centimetres because that is what the API stores.
@immutable
class Height implements Comparable<Height> {
  const Height.fromCentimetres(this.centimetres);

  const Height.fromFeetInches({required int feet, required int inches})
    : centimetres = (feet * 12 + inches) * _cmPerInch;

  /// 5'10" — a middling adult height, used before the user has told us theirs.
  const Height.defaultValue() : this.fromFeetInches(feet: 5, inches: 10);

  static const double _cmPerInch = 2.54;

  final double centimetres;

  double get totalInches => centimetres / _cmPerInch;

  /// Rounded to the nearest whole inch, then split — so 5'11.6" reads as 6'0"
  /// rather than 5'11".
  int get feet => _roundedInches ~/ 12;

  int get inches => _roundedInches % 12;

  int get wholeCentimetres => centimetres.round();

  int get _roundedInches => totalInches.round();

  @override
  int compareTo(Height other) => centimetres.compareTo(other.centimetres);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Height &&
          // Tolerance of a hundredth of a centimetre: values round-trip through
          // ft/in and back, so exact float equality would be meaningless.
          (other.centimetres - centimetres).abs() < 0.01;

  @override
  int get hashCode => (centimetres * 100).round();

  @override
  String toString() => 'Height(${centimetres.toStringAsFixed(1)}cm)';
}

/// A weight, stored in kilograms because that is what the API stores.
@immutable
class Weight implements Comparable<Weight> {
  const Weight.fromKilograms(this.kilograms);

  const Weight.fromPounds(num pounds) : kilograms = pounds * _kgPerPound;

  /// 160 lb.
  const Weight.defaultValue() : this.fromPounds(160);

  static const double _kgPerPound = 0.45359237;

  final double kilograms;

  double get pounds => kilograms / _kgPerPound;

  int get wholePounds => pounds.round();

  int get wholeKilograms => kilograms.round();

  @override
  int compareTo(Weight other) => kilograms.compareTo(other.kilograms);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Weight && (other.kilograms - kilograms).abs() < 0.01;

  @override
  int get hashCode => (kilograms * 100).round();

  @override
  String toString() => 'Weight(${kilograms.toStringAsFixed(1)}kg)';
}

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

/// The ranges the spinners offer, and the arithmetic for mapping a value to a
/// wheel index and back.
abstract final class MeasurementRanges {
  static const int minFeet = 3;
  static const int maxFeet = 7;
  static const int minCentimetres = 90;
  static const int maxCentimetres = 230;

  static const int minPounds = 60;
  static const int maxPounds = 450;
  static const int minKilograms = 25;
  static const int maxKilograms = 205;

  /// Nobody younger than this is signing up for a track day unaccompanied, and
  /// the upper bound keeps the year wheel a sensible length.
  static const int minAgeYears = 13;
  static const int maxAgeYears = 100;

  static List<int> get feet => <int>[
    for (int f = minFeet; f <= maxFeet; f++) f,
  ];

  static const List<int> inches = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

  static List<int> get centimetres => <int>[
    for (int c = minCentimetres; c <= maxCentimetres; c++) c,
  ];

  static List<int> get pounds => <int>[
    for (int p = minPounds; p <= maxPounds; p++) p,
  ];

  static List<int> get kilograms => <int>[
    for (int k = minKilograms; k <= maxKilograms; k++) k,
  ];

  static List<int> years(DateTime now) => <int>[
    for (int y = now.year - maxAgeYears; y <= now.year - minAgeYears; y++) y,
  ];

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
