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
  // These providers are autoDispose; without a listener, reading `.future`
  // would tear them down and rebuild them mid-test.
  container.listen<AsyncValue<ApiProfile?>>(
    profileProvider,
    (_, _) {},
    fireImmediately: true,
  );
  return container;
}

void main() {
  group('profileProvider', () {
    test('loads the profile for the backend user id', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _userJson(),
        _profileJson(),
      ]);
      final ProviderContainer container = _container(http);

      final ApiProfile? profile = await container.read(profileProvider.future);

      expect(profile, isNotNull);
      expect(profile!.username, 'apexhunter');
      expect(profile.displayName, 'Dale Fisher');
      // The user's internal UUID, not the provider id, addresses the profile.
      expect(http.paths.last, '/api/v1/profiles/user-uuid');
    });

    test('a 404 means no profile yet, not an error', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _userJson(),
        const NotFoundFailure(),
      ]);
      final ProviderContainer container = _container(http);

      expect(await container.read(profileProvider.future), isNull);
    });

    test('any other failure still propagates', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _userJson(),
        const ServerFailure(statusCode: 500),
      ]);
      final ProviderContainer container = _container(http);

      expect(
        () => container.read(profileProvider.future),
        throwsA(isA<ServerFailure>()),
      );
    });

    test('a failure fetching the user propagates too', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const UnauthorizedFailure(),
      ]);
      final ProviderContainer container = _container(http);

      expect(
        () => container.read(profileProvider.future),
        throwsA(isA<UnauthorizedFailure>()),
      );
    });
  });

  group('ApiProfile', () {
    test('reads the fields the API sends', () {
      final ApiProfile profile = ApiProfile.fromJson(_profileJson());

      expect(profile.username, 'apexhunter');
      expect(profile.displayName, 'Dale Fisher');
    });

    test('tolerates the fields Go omits when they are zero', () {
      final ApiProfile profile = ApiProfile.fromJson(<String, Object?>{
        'id': 'profile-uuid',
        'user_id': 'user-uuid',
        'username': 'apexhunter',
      });

      expect(profile.firstName, isNull);
      // Falls back to the username when there is no name to show.
      expect(profile.displayName, 'apexhunter');
    });
  });

  group('ProfileInput', () {
    test('omits everything that was not set', () {
      const ProfileInput input = ProfileInput(username: 'apexhunter');

      expect(input.toJson(), <String, Object?>{'username': 'apexhunter'});
    });

    test('sends the name', () {
      const ProfileInput input = ProfileInput(
        username: 'apexhunter',
        firstName: 'Dale',
        lastName: 'Fisher',
      );

      expect(input.toJson(), <String, Object?>{
        'username': 'apexhunter',
        'first_name': 'Dale',
        'last_name': 'Fisher',
      });
    });
  });
}
