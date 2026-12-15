import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../storage/key_value_store.dart';
import '../storage/storage_providers.dart';

/// Holds the light/dark preference and persists it.
///
/// Defaults to [ThemeMode.system]; both themes are first-class, neither is an
/// afterthought.
class ThemeModeController extends Notifier<ThemeMode> {
  /// Public because sign-out has to name the preferences it keeps: this one
  /// describes the handset, not the account that was signed into it.
  static const String storageKey = 'settings.themeMode';

  @override
  ThemeMode build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    return _parse(store.getString(storageKey));
  }

  Future<void> set(ThemeMode mode) async {
    if (mode == state) return;
    state = mode;
    await ref.read(keyValueStoreProvider).setString(storageKey, mode.name);
  }

  static ThemeMode _parse(String? name) {
    return ThemeMode.values.firstWhere(
      (ThemeMode mode) => mode.name == name,
      orElse: () => ThemeMode.system,
    );
  }
}

final NotifierProvider<ThemeModeController, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(
      ThemeModeController.new,
      name: 'themeMode',
    );
