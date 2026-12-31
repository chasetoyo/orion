import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';

/// Whether this phone may send usage counts and crash reports. Null until the
/// driver has been asked, which counts as no.
class UsageSharingController extends Notifier<bool?> {
  /// Public so sign-out can keep it: the answer is about this phone, and
  /// signing out must neither undo it nor ask again.
  static const String storageKey = 'settings.shareUsage';

  @override
  bool? build() => ref.watch(keyValueStoreProvider).getBool(storageKey);

  Future<void> set({required bool enabled}) async {
    if (enabled == state) return;
    state = enabled;
    await ref.read(keyValueStoreProvider).setBool(storageKey, value: enabled);
  }
}

final NotifierProvider<UsageSharingController, bool?> usageSharingProvider =
    NotifierProvider<UsageSharingController, bool?>(
      UsageSharingController.new,
      name: 'usageSharing',
    );

/// Whether this build can report at all. Only such a build asks. Overridden in
/// `bootstrap.dart`.
final Provider<bool> canReportUsageProvider = Provider<bool>(
  (Ref ref) => false,
  name: 'canReportUsage',
);
