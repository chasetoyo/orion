import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';

/// Whether a circuit session pauses while the car is stopped. On by default.
class PauseWhenStoppedController extends Notifier<bool> {
  /// Public so sign-out can keep it, like the other settings of this phone.
  static const String storageKey = 'settings.pauseWhenStopped';

  @override
  bool build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    return store.getBool(storageKey) ?? true;
  }

  Future<void> set({required bool enabled}) async {
    if (enabled == state) return;
    state = enabled;
    await ref.read(keyValueStoreProvider).setBool(storageKey, value: enabled);
  }
}

final NotifierProvider<PauseWhenStoppedController, bool>
pauseWhenStoppedProvider = NotifierProvider<PauseWhenStoppedController, bool>(
  PauseWhenStoppedController.new,
  name: 'pauseWhenStopped',
);
