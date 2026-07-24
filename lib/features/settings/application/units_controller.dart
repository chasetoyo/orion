import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../l10n/generated/app_strings.dart';

/// Speed and distance units. Imperial by default — the launch cohort is US
/// track-day drivers, and the API reports speed in mph.
enum SpeedUnits {
  imperial,
  metric;

  String label(AppStrings strings) => switch (this) {
    SpeedUnits.imperial => strings.settingsUnitsImperial,
    SpeedUnits.metric => strings.settingsUnitsMetric,
  };
}

class UnitsController extends Notifier<SpeedUnits> {
  static const String _storageKey = 'settings.units';

  @override
  SpeedUnits build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    final String? stored = store.getString(_storageKey);
    return SpeedUnits.values.firstWhere(
      (SpeedUnits units) => units.name == stored,
      orElse: () => SpeedUnits.imperial,
    );
  }

  Future<void> set(SpeedUnits units) async {
    if (units == state) return;
    state = units;
    await ref.read(keyValueStoreProvider).setString(_storageKey, units.name);
  }
}

final NotifierProvider<UnitsController, SpeedUnits> unitsProvider =
    NotifierProvider<UnitsController, SpeedUnits>(
      UnitsController.new,
      name: 'units',
    );
