import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/profile/application/driver_stats_controller.dart';
import 'package:orion/features/profile/application/profile_cache.dart';
import 'package:orion/features/sessions/application/session_sync_controller.dart';
import 'package:orion/services/api/models/api_driver_stats.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/scripted_http_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

Map<String, Object?> _json(int laps, {bool updating = false}) =>
    <String, Object?>{
      'distance_m': 1000.0 * laps,
      'driving_time_ms': 60000 * laps,
      'lap_count': laps,
      'tracks': <Object?>[],
      'updating': updating,
    };

ApiDriverStats _stats(int laps, {bool updating = false}) =>
    ApiDriverStats.fromJson(_json(laps, updating: updating));

void main() {
  late InMemoryKeyValueStore store;
  late ScriptedHttpService http;
  late List<AsyncValue<ApiDriverStats>> seen;

  setUp(() {
    store = InMemoryKeyValueStore();
    seen = <AsyncValue<ApiDriverStats>>[];
  });

  ProviderContainer open(List<Object?> script) {
    http = ScriptedHttpService(script);
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(store),
        authServiceProvider.overrideWithValue(
          FakeAuthService(initialUser: _user),
        ),
        httpServiceProvider.overrideWithValue(http),
      ],
    );
    addTearDown(container.dispose);
    container.listen<AsyncValue<ApiDriverStats>>(
      driverStatsProvider,
      (_, AsyncValue<ApiDriverStats> next) => seen.add(next),
      fireImmediately: true,
    );
    return container;
  }

  Future<void> save(ApiDriverStats stats) =>
      ProfileCache(store).writeStats(firebaseAuthId: 'uid-1', stats: stats);

  test('shows the saved totals at once and then the new ones', () async {
    await save(_stats(5));
    final ProviderContainer container = open(<Object?>[_json(6)]);

    expect(container.read(driverStatsProvider).valueOrNull, _stats(5));
    await pumpEventQueue();

    expect(container.read(driverStatsProvider).valueOrNull, _stats(6));
    expect(ProfileCache(store).readStats('uid-1'), _stats(6));
  });

  test('keeps the saved totals when the server cannot be reached', () async {
    await save(_stats(5));
    final ProviderContainer container = open(<Object?>[const NetworkFailure()]);
    await pumpEventQueue();

    expect(container.read(driverStatsProvider).valueOrNull, _stats(5));
    expect(container.read(driverStatsProvider).hasError, isFalse);
  });

  test('is an error only with nothing saved', () async {
    final ProviderContainer container = open(<Object?>[const NetworkFailure()]);
    await pumpEventQueue();

    expect(container.read(driverStatsProvider).error, isA<NetworkFailure>());
  });

  test('a sync that changed the sessions fetches again', () async {
    final ProviderContainer container = open(<Object?>[_json(5), _json(6)]);
    await pumpEventQueue();

    container.read(sessionDataVersionProvider.notifier).state++;
    await pumpEventQueue();

    expect(container.read(driverStatsProvider).valueOrNull, _stats(6));
  });

  test('asks again while the server is updating, then stops', () {
    fakeAsync((FakeAsync async) {
      final ProviderContainer container = open(<Object?>[
        _json(5, updating: true),
        _json(5, updating: true),
        _json(6),
      ]);
      async.flushMicrotasks();
      final int rebuilds = seen.length;

      async.elapse(DriverStatsController.retryInterval);
      expect(http.paths, hasLength(2));
      expect(seen, hasLength(rebuilds), reason: 'nothing changed');

      async.elapse(DriverStatsController.retryInterval);
      expect(container.read(driverStatsProvider).valueOrNull, _stats(6));

      async.elapse(const Duration(minutes: 5));
      expect(http.paths, hasLength(3));
    });
  });

  test('gives up asking after a minute', () {
    fakeAsync((FakeAsync async) {
      open(<Object?>[for (int i = 0; i < 30; i++) _json(5, updating: true)]);
      async.elapse(const Duration(minutes: 5));

      expect(http.paths, hasLength(13));
    });
  });

  test('a closed profile stops asking', () {
    fakeAsync((FakeAsync async) {
      final ProviderContainer container = open(<Object?>[
        _json(5, updating: true),
      ]);
      async.flushMicrotasks();
      container.dispose();
      async.elapse(const Duration(minutes: 5));

      expect(http.paths, hasLength(1));
    });
  });
}
