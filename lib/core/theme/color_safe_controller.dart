import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/key_value_store.dart';
import '../storage/storage_providers.dart';

/// Holds the colorblind-friendly colors preference and persists it.
class ColorSafeController extends Notifier<bool> {
  /// Public so sign-out can keep it: it describes whoever is looking at this
  /// phone, not the account signed into it.
  static const String storageKey = 'settings.colorSafe';

  @override
  bool build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    return store.getBool(storageKey) ?? false;
  }

  Future<void> set({required bool enabled}) async {
    if (enabled == state) return;
    state = enabled;
    await ref.read(keyValueStoreProvider).setBool(storageKey, value: enabled);
  }
}

final NotifierProvider<ColorSafeController, bool> colorSafeProvider =
    NotifierProvider<ColorSafeController, bool>(
      ColorSafeController.new,
      name: 'colorSafe',
    );
