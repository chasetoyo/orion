import 'package:intl/intl.dart';

import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';

/// How a driver's totals are written. Shared by the profile and the screen
/// that splits them up, so a figure reads the same in both places.
abstract final class DriverTotalsLabels {
  /// The figure alone, without its unit. One decimal below ten, so a first
  /// short session doesn't round down to nothing.
  static String distance(double metres, UnitSystem units, AppStrings strings) {
    final Distance distance = Distance.fromMetres(metres);
    final double value = switch (units) {
      UnitSystem.imperial => distance.miles,
      UnitSystem.metric => distance.kilometres,
    };
    return NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: value > 0 && value < 9.95 ? 1 : 0,
    ).format(value);
  }

  static String distanceUnit(UnitSystem units, AppStrings strings) =>
      switch (units) {
        UnitSystem.imperial => strings.unitMilesShort,
        UnitSystem.metric => strings.unitKilometresShort,
      };

  /// "23h 24m", or "24m" under an hour.
  static String time(int milliseconds, AppStrings strings) {
    final int minutes = milliseconds ~/ Duration.millisecondsPerMinute;
    final int hours = minutes ~/ Duration.minutesPerHour;
    if (hours == 0) return strings.profileMinutes(minutes);
    return strings.profileHoursMinutes(
      count(hours, strings),
      minutes % Duration.minutesPerHour,
    );
  }

  static String count(int value, AppStrings strings) =>
      NumberFormat.decimalPattern(strings.localeName).format(value);
}
