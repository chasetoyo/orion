import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/key_value_store.dart';
import '../storage/storage_providers.dart';

/// Holds the light/dark preference and persists it.
///
/// Defaults to [ThemeMode.system]; both themes are first-class, neither is an
/// afterthought.
class ThemeModeController extends Notifier<ThemeMode> {
  static const String _storageKey = 'settings.themeMode';

  @override
  ThemeMode build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    return _parse(store.getString(_storageKey));
  }

  Future<void> set(ThemeMode mode) async {
    if (mode == state) return;
    state = mode;
    await ref.read(keyValueStoreProvider).setString(_storageKey, mode.name);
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
