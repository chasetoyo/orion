import 'package:intl/intl.dart';

import '../../l10n/generated/app_strings.dart';
import 'measurements.dart';

/// Display formatting for measurements.
///
/// Kept apart from the value objects so `measurements.dart` stays pure
/// arithmetic with no localization dependency.
extension HeightLabels on Height {
  String label(UnitSystem system, AppStrings strings) => switch (system) {
    UnitSystem.imperial => strings.profileHeightImperial(feet, inches),
    UnitSystem.metric => strings.profileHeightMetric(wholeCentimetres),
  };
}

extension WeightLabels on Weight {
  String label(UnitSystem system, AppStrings strings) => switch (system) {
    UnitSystem.imperial => strings.profileWeightImperial(wholePounds),
    UnitSystem.metric => strings.profileWeightMetric(wholeKilograms),
  };
}

extension DistanceLabels on Distance {
  /// How far away something is — miles or kilometres.
  ///
  /// One decimal below ten so a nearby circuit doesn't collapse to "0", whole
  /// numbers above it because nobody cares about a tenth of a mile at
  /// motorway range.
  String awayLabel(UnitSystem system, AppStrings strings) {
    final double value = switch (system) {
      UnitSystem.imperial => miles,
      UnitSystem.metric => kilometres,
    };
    final String formatted = _format(
      value,
      strings.localeName,
      decimals: value < 10 ? 1 : 0,
    );
    return switch (system) {
      UnitSystem.imperial => strings.trackDistanceMiles(formatted),
      UnitSystem.metric => strings.trackDistanceKilometres(formatted),
    };
  }

  /// How long a lap is.
  ///
  /// Switches unit at a kilometre: a kart circuit reads far better as "486 ft"
  /// than as "0.09 mi".
  String lengthLabel(UnitSystem system, AppStrings strings) {
    final bool isShort = metres < 1000;
    final String locale = strings.localeName;

    return switch ((system, isShort)) {
      (UnitSystem.imperial, true) => strings.trackLengthFeet(
        _format(feet, locale, decimals: 0),
      ),
      (UnitSystem.imperial, false) => strings.trackLengthMiles(
        _format(miles, locale, decimals: 2),
      ),
      (UnitSystem.metric, true) => strings.trackLengthMetres(
        _format(metres, locale, decimals: 0),
      ),
      (UnitSystem.metric, false) => strings.trackLengthKilometres(
        _format(kilometres, locale, decimals: 2),
      ),
    };
  }

  /// Grouping separators come from the locale, so "1,240" and "1.240" both
  /// come out right without the call sites knowing.
  static String _format(double value, String locale, {required int decimals}) {
    final NumberFormat format = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: decimals,
    );
    return format.format(value);
  }
}
