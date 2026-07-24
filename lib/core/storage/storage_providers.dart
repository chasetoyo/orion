import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'key_value_store.dart';

/// Overridden in `bootstrap.dart` with an opened [SharedPreferencesStore], and
/// in tests with an [InMemoryKeyValueStore].
final Provider<KeyValueStore> keyValueStoreProvider = Provider<KeyValueStore>(
  (Ref ref) => throw StateError(
    'keyValueStoreProvider must be overridden during bootstrap.',
  ),
  name: 'keyValueStore',
);
