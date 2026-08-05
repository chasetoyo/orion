import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';

/// Whether to warn before a session that will record less than it could.
const String warnBeforeStartKey = 'lapTimer.warnBeforeStart';

/// On until a driver turns it off.
///
/// Absent reads as true rather than false, so the first session after an
/// install is warned about. One global flag, not one per reason: a second flag
/// buys precision nobody asked for and doubles the state to reason about.
class WarnBeforeStartController extends Notifier<bool> {
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  bool build() =>
      ref.watch(keyValueStoreProvider).getBool(warnBeforeStartKey) ?? true;

  Future<void> set({required bool value}) async {
    if (value == state) return;
    state = value;
    await _prefs.setBool(warnBeforeStartKey, value: value);
  }
}

final NotifierProvider<WarnBeforeStartController, bool>
warnBeforeStartProvider = NotifierProvider<WarnBeforeStartController, bool>(
  WarnBeforeStartController.new,
  name: 'warnBeforeStart',
);
