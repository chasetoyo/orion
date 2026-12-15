import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/profile/application/profile_providers.dart';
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

Map<String, Object?> _profileJson() => <String, Object?>{
  'id': 'profile-uuid',
  'user_id': 'user-uuid',
  'username': 'apexhunter',
  'first_name': 'Dale',
  'last_name': 'Fisher',
};

ProviderContainer _container(ScriptedHttpService http) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(http),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Watches the profile the way the drawer does, then stops — which is what
/// closing the drawer amounts to.
///
/// Errors are swallowed rather than rethrown: a failed load is one of the
/// cases under test, and it is asserted at the read site instead.
Future<void> _openAndCloseDrawer(ProviderContainer container) async {
  final ProviderSubscription<AsyncValue<ApiProfile?>> sub = container
      .listen<AsyncValue<ApiProfile?>>(
        profileProvider,
        (AsyncValue<ApiProfile?>? previous, AsyncValue<ApiProfile?> next) {},
        fireImmediately: true,
        onError: (Object error, StackTrace stackTrace) {},
      );
  try {
    await container.read(profileProvider.future);
  } on AppFailure {
    // Expected in the failure test.
  }
  sub.close();
  // Auto-disposal is scheduled, not immediate, so give it the turn it needs.
  await pumpEventQueue();
}

void main() {
  test('reopening the drawer does not refetch the profile', () async {
    // The reason the header flashed on *every* open rather than once: the
    // identity chain is autoDispose and the drawer is its only listener, so
    // closing the drawer tore it down and the next open started again from
    // nothing — two round trips, and a header with no name for the duration.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _userJson(),
      _profileJson(),
    ]);
    final ProviderContainer container = _container(http);

    await _openAndCloseDrawer(container);
    expect(http.paths, hasLength(2));

    // A second open with nothing left in the script: it must be served from
    // what was already fetched, or this throws "ran out of responses".
    await _openAndCloseDrawer(container);
    expect(http.paths, hasLength(2));
    expect(
      container.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
    );
  });

  test('an account with no profile is remembered too', () async {
    // A 404 is an answer. Without pinning it, a driver who has not set up a
    // profile pays for the round trip on every single drawer open to be told
    // the same thing.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _userJson(),
      const NotFoundFailure(),
    ]);
    final ProviderContainer container = _container(http);

    await _openAndCloseDrawer(container);
    await _openAndCloseDrawer(container);

    expect(http.paths, hasLength(2));
    expect(container.read(profileProvider).valueOrNull, isNull);
    expect(container.read(profileProvider).hasValue, isTrue);
  });

  test('a failure is not cached, so the next open retries', () async {
    // The other half of pinning only successes: a driver who opened the drawer
    // with no signal must not be stuck on that error until they restart the
    // app.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
      _userJson(),
      _profileJson(),
    ]);
    final ProviderContainer container = _container(http);

    await _openAndCloseDrawer(container);
    expect(http.paths, hasLength(1));

    // Reopening tries again rather than serving the cached error until the app
    // restarts — three requests in total, so the retry really went out.
    await _openAndCloseDrawer(container);
    expect(http.paths, hasLength(3));
    expect(
      container.read(profileProvider).valueOrNull?.displayName,
      'Dale Fisher',
    );
  });
}
