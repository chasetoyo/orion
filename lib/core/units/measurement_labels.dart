import 'package:intl/intl.dart';

import '../../l10n/generated/app_strings.dart';
import 'lap_time.dart';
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

extension SpeedLabels on Speed {
  /// Whole units either way — a fraction of a mph or km/h at these speeds is
  /// noise.
  String label(UnitSystem system, AppStrings strings) => switch (system) {
    UnitSystem.imperial => strings.sessionSummaryTopSpeedMph('$wholeMph'),
    UnitSystem.metric => strings.sessionSummaryTopSpeedKph('$wholeKph'),
  };
}

extension LapTimeLabels on LapTime {
  /// `1:28.412`, or `45.231` under a minute — sector times on a short config
  /// don't need a leading "0:".
  ///
  /// Deliberately not locale-formatted: a timing readout is read the same way
  /// at every circuit, the same way a stopwatch is. Grouping separators and a
  /// substituted decimal comma would only make a lap time harder to compare
  /// at a glance, which is the one thing this string exists to make easy.
  String get label {
    final String millis = thousandths.toString().padLeft(3, '0');
    final String secs = seconds.toString().padLeft(isUnderMinute ? 1 : 2, '0');
    return isUnderMinute ? '$secs.$millis' : '$minutes:$secs.$millis';
  }

  /// `1:28.41`, or `45.21` under a minute — [label] with the thousandths
  /// dropped.
  ///
  /// For the live stopwatch, where the third digit changes faster than anyone
  /// can read it and costs width the readout would rather spend on height.
  /// Truncated rather than rounded, the way timing gear reports it: a lap is
  /// never credited with time it has not yet run.
  String get shortLabel {
    final String hundredths = (thousandths ~/ 10).toString().padLeft(2, '0');
    final String secs = seconds.toString().padLeft(isUnderMinute ? 1 : 2, '0');
    return isUnderMinute ? '$secs.$hundredths' : '$minutes:$secs.$hundredths';
  }

  /// `1:28.4`, or `45.2` under a minute, for a predicted lap: an estimate
  /// read to the hundredth would claim more than it knows.
  String get tenthsLabel {
    final int tenths = thousandths ~/ 100;
    final String secs = seconds.toString().padLeft(isUnderMinute ? 1 : 2, '0');
    return isUnderMinute ? '$secs.$tenths' : '$minutes:$secs.$tenths';
  }

  /// Elapsed wall time — `12:04`, or `1:05:22` once past the hour.
  ///
  /// For a session total, where the fractions [label] carries are noise: that
  /// number answers "how long have I been out", and nobody has ever wanted it
  /// to the millisecond.
  String get clockLabel {
    final int totalSeconds = milliseconds ~/ 1000;
    final int hours = totalSeconds ~/ 3600;
    final int wholeMinutes = (totalSeconds % 3600) ~/ 60;
    final String secs = (totalSeconds % 60).toString().padLeft(2, '0');
    if (hours == 0) return '$wholeMinutes:$secs';
    return '$hours:${wholeMinutes.toString().padLeft(2, '0')}:$secs';
  }

  /// The same clock with a tenth on it — `12:37.9`.
  ///
  /// For the running session total on the stopwatch, and only there. The tenth
  /// carries no information a driver wants; it is there because it moves, and
  /// a total that visibly ticks is the cheapest way to say the session is
  /// still recording. Anywhere the number is read after the fact, use
  /// [clockLabel].
  String get runningClockLabel {
    final int tenths = (milliseconds % 1000) ~/ 100;
    return '$clockLabel.$tenths';
  }

  /// Signed delta against a reference time (a best lap, an optimal lap):
  /// `+1.43` / `−0.21`.
  ///
  /// Two decimal places in seconds — millisecond precision reads as noise at
  /// delta scale — and the sign is never omitted, including for a dead-even
  /// `0.00`, so a tie doesn't read as a missing value.
  String deltaLabel(LapTime reference) {
    final double deltaSeconds = differenceTo(reference) / 1000;
    final String sign = deltaSeconds < 0 ? '−' : '+';
    return '$sign${deltaSeconds.abs().toStringAsFixed(2)}';
  }
}
