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
