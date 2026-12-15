import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';

/// One preference for every measurement in the app: speed on the lap timer,
/// and height and weight on the profile.
///
/// Imperial by default — the launch cohort is US track-day drivers, and the API
/// reports speed in mph.
class UnitsController extends Notifier<UnitSystem> {
  /// Public for the same reason as [ThemeModeController.storageKey]: which
  /// units a driver reads speed in is a property of the phone in the cradle,
  /// so sign-out leaves it alone.
  static const String storageKey = 'settings.units';

  @override
  UnitSystem build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    final String? stored = store.getString(storageKey);
    return UnitSystem.values.firstWhere(
      (UnitSystem units) => units.name == stored,
      orElse: () => UnitSystem.imperial,
    );
  }

  Future<void> set(UnitSystem units) async {
    if (units == state) return;
    state = units;
    await ref.read(keyValueStoreProvider).setString(storageKey, units.name);
  }
}

final NotifierProvider<UnitsController, UnitSystem> unitsProvider =
    NotifierProvider<UnitsController, UnitSystem>(
      UnitsController.new,
      name: 'units',
    );

extension UnitSystemLabels on UnitSystem {
  /// The settings row label, naming every unit the choice governs.
  String label(AppStrings strings) => switch (this) {
    UnitSystem.imperial => strings.settingsUnitsImperial,
    UnitSystem.metric => strings.settingsUnitsMetric,
  };

  /// Just the system's name, for a row that carries its units beneath it.
  String title(AppStrings strings) => switch (this) {
    UnitSystem.imperial => strings.settingsUnitsImperialName,
    UnitSystem.metric => strings.settingsUnitsMetricName,
  };

  /// The units the choice governs.
  String detail(AppStrings strings) => switch (this) {
    UnitSystem.imperial => strings.settingsUnitsImperialDetail,
    UnitSystem.metric => strings.settingsUnitsMetricDetail,
  };
}
