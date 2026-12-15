import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/profile/application/gender.dart';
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
  'gender': 'male',
  'height_cm': 177.8,
  'weight_kg': 72.5748,
  'birthday': '1993-03-14T00:00:00Z',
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

      expect(profile.heightCm, closeTo(177.8, 0.01));
      expect(profile.weightKg, closeTo(72.57, 0.01));
      expect(profile.birthday?.year, 1993);
      expect(Gender.fromApi(profile.gender), Gender.male);
    });

    test('keeps the birthday on the day the server stored it', () {
      // Go sends the date as midnight UTC. Dragged into a local zone west of
      // Greenwich that lands on the day before, and the driver's birthday
      // reads a day early on every screen that shows it.
      final ApiProfile profile = ApiProfile.fromJson(<String, Object?>{
        'id': 'profile-uuid',
        'user_id': 'user-uuid',
        'username': 'apexhunter',
        'birthday': '1993-03-14T00:00:00Z',
      });

      expect(profile.birthday?.year, 1993);
      expect(profile.birthday?.month, 3);
      expect(profile.birthday?.day, 14);
    });

    test('tolerates the fields Go omits when they are zero', () {
      final ApiProfile profile = ApiProfile.fromJson(<String, Object?>{
        'id': 'profile-uuid',
        'user_id': 'user-uuid',
        'username': 'apexhunter',
      });

      expect(profile.firstName, isNull);
      expect(profile.heightCm, isNull);
      expect(profile.weightKg, isNull);
      expect(profile.birthday, isNull);
      // Falls back to the username when there is no name to show.
      expect(profile.displayName, 'apexhunter');
    });
  });

  group('ProfileInput', () {
    test('omits everything that was not set', () {
      const ProfileInput input = ProfileInput(username: 'apexhunter');

      expect(input.toJson(), <String, Object?>{'username': 'apexhunter'});
    });

    test('sends measurements in the units the API stores', () {
      final ProfileInput input = ProfileInput(
        username: 'apexhunter',
        firstName: 'Dale',
        lastName: 'Fisher',
        gender: Gender.male.apiValue,
        heightCm: 177.8,
        weightKg: 72.5748,
        birthday: DateTime(1993, 3, 14),
      );

      final Map<String, Object?> json = input.toJson();

      expect(json['height_cm'], 177.8);
      expect(json['weight_kg'], 72.5748);
      expect(json['gender'], 'male');
      // Date only. Perseus parses this with `time.Parse("2006-01-02", …)` and
      // stores NULL when that fails, so a full RFC3339 timestamp is not a
      // more precise version of the same thing — it is a birthday thrown away.
      expect(json['birthday'], '1993-03-14');
    });

    test('sends the birthday as written, whatever the zone', () {
      // A birthday is a date on a calendar, not an instant. Normalising to UTC
      // first moves it a day for anyone east of Greenwich.
      final ProfileInput input = ProfileInput(
        birthday: DateTime(1993, 3, 14, 23, 30),
      );

      expect(input.toJson()['birthday'], '1993-03-14');
    });
  });

  group('Gender', () {
    test('maps known API values', () {
      expect(Gender.fromApi('female'), Gender.female);
      expect(Gender.fromApi('  MALE '), Gender.male);
    });

    test('maps absent and unrecognised values to null', () {
      expect(Gender.fromApi(null), isNull);
      expect(Gender.fromApi(''), isNull);
      expect(Gender.fromApi('helicopter'), isNull);
    });
  });
}
