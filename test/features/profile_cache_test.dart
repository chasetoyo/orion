import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/profile/application/profile_cache.dart';
import 'package:orion/features/profile/application/profile_providers.dart';
import 'package:orion/services/api/models/api_driver_stats.dart';
import 'package:orion/services/api/models/api_profile.dart';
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

Map<String, Object?> _userJson() => <String, Object?>{
  'id': 'user-uuid',
  'firebase_auth_id': 'uid-1',
};

Map<String, Object?> _profileJson({String firstName = 'Dale'}) =>
    <String, Object?>{
      'id': 'profile-uuid',
      'user_id': 'user-uuid',
      'username': 'apexhunter',
      'first_name': firstName,
      'last_name': 'Fisher',
    };

/// One handset across two launches: the store outlives the container the way
/// shared preferences outlive a process.
ProviderContainer _launch(KeyValueStore store, ScriptedHttpService http) {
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
  container.listen<AsyncValue<ApiProfile?>>(
    profileProvider,
    (AsyncValue<ApiProfile?>? _, AsyncValue<ApiProfile?> _) {},
    fireImmediately: true,
    onError: (Object _, StackTrace _) {},
  );
  return container;
}

void main() {
  test('a second launch has the profile before it asks anyone', () async {
    final KeyValueStore store = InMemoryKeyValueStore();

    final ProviderContainer first = _launch(
      store,
      ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
    );
    await first.read(profileProvider.future);

    // Nothing in the script and no network at all — the second launch must
    // still know who the driver is, and know it in the same turn rather than
    // after a frame of skeleton.
    final ProviderContainer second = _launch(
      store,
      ScriptedHttpService(<Object?>[
        const NetworkFailure(),
        const NetworkFailure(),
      ]),
    );

    expect(
      second.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
      reason: 'the cached profile should be the provider\'s first state',
    );
    expect(second.read(profileProvider).isLoading, isFalse);

    // The refresh behind it fails, and that must change nothing on screen.
    await pumpEventQueue();
    expect(
      second.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
    );
    expect(second.read(profileProvider).hasError, isFalse);
  });

  test('the refresh behind the cache corrects it', () async {
    final KeyValueStore store = InMemoryKeyValueStore();

    final ProviderContainer first = _launch(
      store,
      ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
    );
    await first.read(profileProvider.future);

    final ProviderContainer second = _launch(
      store,
      ScriptedHttpService(<Object?>[
        _userJson(),
        _profileJson(firstName: 'Danica'),
      ]),
    );

    expect(
      second.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
    );
    await pumpEventQueue();
    expect(
      second.read(profileProvider).valueOrNull?.displayName,
      'Danica Fisher',
    );
  });

  test('refresh reports the failure and keeps the profile', () async {
    final KeyValueStore store = InMemoryKeyValueStore();
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _userJson(),
      _profileJson(),
      const NetworkFailure(),
    ]);
    final ProviderContainer container = _launch(store, http);
    await container.read(profileProvider.future);

    // What pull-to-refresh does: the failure comes back to be reported next to
    // the profile rather than replacing it.
    final AppFailure? failure = await container
        .read(profileProvider.notifier)
        .refresh();

    expect(failure, isA<NetworkFailure>());
    expect(
      container.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
    );
    expect(container.read(profileProvider).hasError, isFalse);
  });

  test(
    'an account with no profile is cached as an answer, not a miss',
    () async {
      final KeyValueStore store = InMemoryKeyValueStore();

      final ProviderContainer first = _launch(
        store,
        ScriptedHttpService(<Object?>[_userJson(), const NotFoundFailure()]),
      );
      expect(await first.read(profileProvider.future), isNull);

      // A new sign-up who never filled one in should not pay two round trips per
      // launch to be told the same 404 — the second launch already knows.
      final ProviderContainer second = _launch(
        store,
        ScriptedHttpService(<Object?>[
          const NetworkFailure(),
          const NetworkFailure(),
        ]),
      );

      final AsyncValue<ApiProfile?> state = second.read(profileProvider);
      expect(state.hasValue, isTrue);
      expect(state.valueOrNull, isNull);
    },
  );

  test('the cache refuses to answer for a different identity', () {
    final KeyValueStore store = InMemoryKeyValueStore();
    final ProfileCache cache = ProfileCache(store);

    _launch(store, ScriptedHttpService(<Object?>[_userJson(), _profileJson()]));

    // Belt and braces beside sign-out, which wipes the store: a record is only
    // ever handed back to the identity it describes.
    expect(cache.readUser('someone-else'), isNull);
    expect(cache.readProfile('another-user-uuid'), isNull);
  });

  test('a cached profile survives the round trip through storage', () async {
    final KeyValueStore store = InMemoryKeyValueStore();
    final ProviderContainer container = _launch(
      store,
      ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
    );
    await container.read(profileProvider.future);

    final ApiProfile? cached = ProfileCache(
      store,
    ).readProfile('user-uuid')?.profile;

    expect(cached, isNotNull);
    expect(cached!.username, 'apexhunter');
    expect(cached.displayName, 'Dale Fisher');
  });

  test('saved totals belong to one account', () async {
    final ProfileCache cache = ProfileCache(InMemoryKeyValueStore());
    const ApiDriverStats stats = ApiDriverStats(
      distanceM: 1200.5,
      drivingTimeMs: 90000,
      lapCount: 4,
      tracks: <ApiTrackTotals>[
        ApiTrackTotals(
          trackId: 'track-1',
          distanceM: 1000,
          drivingTimeMs: 60000,
          lapCount: 4,
        ),
        ApiTrackTotals(distanceM: 200.5, drivingTimeMs: 30000, lapCount: 0),
      ],
    );
    await cache.writeStats(firebaseAuthId: 'uid-1', stats: stats);

    expect(cache.readStats('uid-1'), stats);
    expect(cache.readStats('someone-else'), isNull);
  });
}
