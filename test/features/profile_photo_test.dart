import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/application/profile_editor_controller.dart';
import 'package:orion/features/profile/application/profile_providers.dart';
import 'package:orion/features/profile/presentation/profile_editor_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_profile.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/media/media_providers.dart';
import 'package:orion/services/media/photo_picker.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_profile_photo_store.dart';
import '../support/scripted_http_service.dart';

const String _oldUrl = '/api/v1/profiles/user-uuid/photo?v=old';
const String _newUrl = '/api/v1/profiles/user-uuid/photo?v=new';

final Uint8List _downloaded = Uint8List.fromList(<int>[1, 2, 3]);
final Uint8List _picked = Uint8List.fromList(<int>[4, 5, 6]);

Map<String, Object?> _profile({String? photo}) => <String, Object?>{
  'id': 'profile-uuid',
  'user_id': 'user-uuid',
  'username': 'apexhunter',
  'first_name': 'Dale',
  'last_name': 'Fisher',
  'profile_photo_url': ?photo,
};

class _Picker implements PhotoPicker {
  @override
  Future<Result<PickedPhoto?>> pick(PhotoSource source) async =>
      Ok<PickedPhoto?>(PickedPhoto(path: '/picked.jpg', bytes: _picked));
}

void main() {
  late FakeProfilePhotoStore store;
  late Map<String, Object?> routes;
  late ScriptedHttpService http;

  setUp(() {
    store = FakeProfilePhotoStore();
    routes = <String, Object?>{
      ApiEndpoints.currentUser: <String, Object?>{
        'id': 'user-uuid',
        'firebase_auth_id': 'uid-1',
      },
      ApiEndpoints.profileOf('user-uuid'): _profile(photo: _oldUrl),
      ApiEndpoints.profilePhotoOf('user-uuid'): _downloaded,
      ApiEndpoints.profile: _profile(photo: _oldUrl),
      ApiEndpoints.profilePhoto: _profile(photo: _newUrl),
    };
    http = ScriptedHttpService(<Object?>[], routes: routes);
  });

  List<Override> overrides() => <Override>[
    authServiceProvider.overrideWithValue(
      FakeAuthService(
        initialUser: const AuthUser(
          id: 'uid-1',
          email: 'driver@example.com',
          isEmailVerified: true,
        ),
      ),
    ),
    httpServiceProvider.overrideWithValue(http),
    keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    photoPickerProvider.overrideWithValue(_Picker()),
    profilePhotoStoreProvider.overrideWithValue(store),
  ];

  Future<ProviderContainer> signedIn() async {
    final ProviderContainer container = ProviderContainer(
      overrides: overrides(),
    );
    addTearDown(container.dispose);
    container
      ..listen<AsyncValue<ApiProfile?>>(profileProvider, (_, _) {})
      ..listen<AsyncValue<String?>>(localProfilePhotoProvider, (_, _) {})
      ..listen<ProfileFormState>(profileEditorControllerProvider, (_, _) {});
    await container.read(profileProvider.future);
    return container;
  }

  int downloads() => http.paths
      .where((String p) => p == ApiEndpoints.profilePhotoOf('user-uuid'))
      .length;

  Future<ProfileFormState> save(ProviderContainer container) async {
    await container
        .read(profileEditorControllerProvider.notifier)
        .save(username: 'apexhunter', firstName: 'Dale', lastName: 'Fisher');
    return container.read(profileEditorControllerProvider);
  }

  test('downloads a photo this device has no copy of', () async {
    final ProviderContainer container = await signedIn();

    expect(
      await container.read(localProfilePhotoProvider.future),
      FakeProfilePhotoStore.pathOf(_oldUrl),
    );
    expect(store.photos[_oldUrl], _downloaded);
  });

  test('uses the copy it has without downloading', () async {
    store.photos[_oldUrl] = _picked;
    final ProviderContainer container = await signedIn();

    expect(await container.read(localProfilePhotoProvider.future), isNotNull);
    expect(downloads(), 0);
  });

  test('a driver with no photo asks for nothing', () async {
    routes[ApiEndpoints.profileOf('user-uuid')] = _profile();
    final ProviderContainer container = await signedIn();

    expect(await container.read(localProfilePhotoProvider.future), isNull);
    expect(downloads(), 0);
  });

  test('a photo is uploaded on save, and not downloaded back', () async {
    store.photos[_oldUrl] = _downloaded;
    final ProviderContainer container = await signedIn();
    final ProfileEditorController editor = container.read(
      profileEditorControllerProvider.notifier,
    );

    await editor.pickPhoto(PhotoSource.library);
    expect(http.paths, isNot(contains(ApiEndpoints.profilePhoto)));

    final ProfileFormState state = await save(container);
    expect(state.saved, isTrue);
    expect(http.writes.last.method, 'PUT');
    expect(http.writes.last.body, _picked);
    expect(
      await container.read(localProfilePhotoProvider.future),
      FakeProfilePhotoStore.pathOf(_newUrl),
    );
    expect(downloads(), 0);
  });

  test('removing takes effect on save', () async {
    store.photos[_oldUrl] = _downloaded;
    routes[ApiEndpoints.profilePhoto] = _profile();
    final ProviderContainer container = await signedIn();

    container.read(profileEditorControllerProvider.notifier).removePhoto();
    expect(store.photos, isNotEmpty);

    expect((await save(container)).saved, isTrue);
    expect(http.writes.last.method, 'DELETE');
    expect(store.photos, isEmpty);
    expect(await container.read(localProfilePhotoProvider.future), isNull);
  });

  test('saving without touching the photo leaves it alone', () async {
    final ProviderContainer container = await signedIn();

    expect((await save(container)).saved, isTrue);
    expect(http.paths, isNot(contains(ApiEndpoints.profilePhoto)));
  });

  testWidgets('a photo that did not upload says so and can be retried', (
    WidgetTester tester,
  ) async {
    const String notice =
        "Your details were saved, but your photo wasn't. "
        'Tap Save to try again.';
    routes
      ..[ApiEndpoints.profileOf('user-uuid')] = _profile()
      ..[ApiEndpoints.profile] = _profile()
      ..[ApiEndpoints.profilePhoto] = const NetworkFailure();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Consumer(
            builder: (BuildContext context, WidgetRef ref, _) =>
                ref.watch(profileProvider).hasValue
                ? TextButton(
                    onPressed: () =>
                        Navigator.of(context).push(ProfileEditorScreen.route()),
                    child: const Text('open'),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await ProviderScope.containerOf(
          tester.element(find.byType(ProfileEditorScreen)),
        )
        .read(profileEditorControllerProvider.notifier)
        .pickPhoto(PhotoSource.library);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text(notice), findsOneWidget);

    routes[ApiEndpoints.profilePhoto] = _profile(photo: _newUrl);
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileEditorScreen), findsNothing);
    expect(store.photos[_newUrl], _picked);
  });
}
