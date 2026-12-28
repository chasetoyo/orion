import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/auth/application/auth_form_controller.dart';
import 'package:orion/features/auth/application/biometric_sign_in_controller.dart';
import 'package:orion/features/auth/application/sign_out_controller.dart';
import 'package:orion/features/auth/presentation/sign_in_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/biometrics/biometric_credential_store.dart';
import 'package:orion/services/biometrics/biometric_providers.dart';
import 'package:orion/services/biometrics/secure_biometric_credential_store.dart';
import 'package:orion/widgets/rl_sheet.dart';
import 'package:orion/widgets/rl_switch_row.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_biometric_credential_store.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);
const SavedCredentials _saved = SavedCredentials(
  email: 'driver@example.com',
  password: 'hunter22',
);
const String _label = 'Sign in with Face ID';

void main() {
  late FakeAuthService auth;
  late FakeBiometricCredentialStore store;
  late InMemoryKeyValueStore prefs;

  setUp(() {
    auth = FakeAuthService();
    store = FakeBiometricCredentialStore();
    prefs = InMemoryKeyValueStore();
  });

  List<Override> overrides() => <Override>[
    authServiceProvider.overrideWithValue(auth),
    biometricCredentialStoreProvider.overrideWithValue(store),
    keyValueStoreProvider.overrideWithValue(prefs),
  ];

  Future<void> saveCredentials() async {
    store.saved = _saved;
    await prefs.setString(BiometricSignInController.storageKey, _user.id);
  }

  group('signing in', () {
    late ProviderContainer container;

    setUp(() async {
      await saveCredentials();
      container = ProviderContainer(overrides: overrides());
      addTearDown(container.dispose);
      container.listen(authFormControllerProvider, (_, _) {});
    });

    Future<AuthFormState> scan() async {
      await container
          .read(authFormControllerProvider.notifier)
          .signInWithBiometrics(prompt: _label);
      return container.read(authFormControllerProvider);
    }

    test('uses the saved credentials', () async {
      final AuthFormState state = await scan();

      expect(auth.calls, contains('signIn:driver@example.com'));
      expect(state.failure, isNull);
      expect(store.saved, isNotNull);
    });

    test('a dismissed prompt shows nothing and keeps the password', () async {
      store.nextFailure = const BiometricFailure(
        BiometricFailureReason.canceled,
      );

      final AuthFormState state = await scan();

      expect(auth.calls, isEmpty);
      expect(state.failure, isNull);
      expect(state.isSubmitting, isFalse);
      expect(store.saved, isNotNull);
    });

    test('a rejected password is deleted', () async {
      auth.nextFailure = const AuthFailure(
        AuthFailureReason.invalidCredentials,
      );

      final AuthFormState state = await scan();

      expect(state.failure, isA<BiometricFailure>());
      expect(store.saved, isNull);
      expect(container.read(biometricSignInControllerProvider), isNull);
    });

    test('being offline does not delete the password', () async {
      auth.nextFailure = const AuthFailure(AuthFailureReason.network);

      final AuthFormState state = await scan();

      expect(state.failure, isA<AuthFailure>());
      expect(store.saved, isNotNull);
      expect(container.read(biometricSignInControllerProvider), _user.id);
    });

    test('credentials the phone discarded turn the setting off', () async {
      store.saved = null;

      final AuthFormState state = await scan();

      expect(auth.calls, isEmpty);
      expect(state.failure, isA<BiometricFailure>());
      expect(container.read(biometricSignInControllerProvider), isNull);
    });
  });

  test('sign-out keeps the setting', () {
    expect(
      SignOutController.keptPreferences,
      contains(BiometricSignInController.storageKey),
    );
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('sign-in screen', () {
    testWidgets('has no button until a password is saved', (
      WidgetTester tester,
    ) async {
      await pump(tester, const SignInScreen());

      expect(find.text(_label), findsNothing);
    });

    testWidgets('the button signs in', (WidgetTester tester) async {
      await saveCredentials();
      await pump(tester, const SignInScreen());

      await tester.ensureVisible(find.text(_label));
      await tester.tap(find.text(_label));
      await tester.pumpAndSettle();

      expect(auth.currentUser?.email, 'driver@example.com');
    });
  });

  group('account settings', () {
    setUp(() => auth = FakeAuthService(initialUser: _user));

    bool switchValue(WidgetTester tester) =>
        tester.widget<RlSwitchRow>(find.byType(RlSwitchRow)).value;

    Future<void> turnOn(WidgetTester tester) async {
      await tester.tap(find.text(_label));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'hunter22');
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
    }

    testWidgets('has no row on a phone without biometrics', (
      WidgetTester tester,
    ) async {
      store = FakeBiometricCredentialStore(kind: null);
      await pump(tester, const AccountSettingsScreen());

      expect(find.byType(RlSwitchRow), findsNothing);
    });

    testWidgets('turning it on checks and saves the password', (
      WidgetTester tester,
    ) async {
      await pump(tester, const AccountSettingsScreen());
      expect(switchValue(tester), isFalse);

      await turnOn(tester);

      expect(auth.calls, contains('signIn:driver@example.com'));
      expect(store.saved?.password, 'hunter22');
      expect(find.byType(RlSheet), findsNothing);
      expect(switchValue(tester), isTrue);
    });

    testWidgets('a wrong password saves nothing', (WidgetTester tester) async {
      await pump(tester, const AccountSettingsScreen());
      auth.nextFailure = const AuthFailure(
        AuthFailureReason.invalidCredentials,
      );

      await turnOn(tester);

      expect(store.saved, isNull);
      expect(find.text("That email and password don't match."), findsOneWidget);
    });

    testWidgets('turning it off deletes the password', (
      WidgetTester tester,
    ) async {
      await saveCredentials();
      await pump(tester, const AccountSettingsScreen());

      await tester.tap(find.text(_label));
      await tester.pumpAndSettle();

      expect(store.saved, isNull);
      expect(switchValue(tester), isFalse);
    });

    Future<void> deleteAccount(WidgetTester tester) async {
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(RlSheet),
          matching: find.text('Delete account'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('deleting the account deletes the password', (
      WidgetTester tester,
    ) async {
      await saveCredentials();
      await pump(tester, const AccountSettingsScreen());

      await deleteAccount(tester);

      expect(store.saved, isNull);
    });

    testWidgets("another driver's password is not shown or deleted", (
      WidgetTester tester,
    ) async {
      store.saved = _saved;
      await prefs.setString(BiometricSignInController.storageKey, 'uid-2');
      await pump(tester, const AccountSettingsScreen());

      expect(switchValue(tester), isFalse);
      await deleteAccount(tester);

      expect(store.saved, isNotNull);
    });
  });

  group('platform errors', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const MethodChannel channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );

    Future<BiometricFailureReason> reasonFor(PlatformException error) async {
      final TestDefaultBinaryMessenger messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(channel, (_) async => throw error);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final Result<SavedCredentials?> result =
          await const SecureBiometricCredentialStore().read(prompt: _label);
      return (result.failureOrNull! as BiometricFailure).reason;
    }

    test('a dismissed prompt is a cancel on both platforms', () async {
      expect(
        await reasonFor(PlatformException(code: 'x', details: -128)),
        BiometricFailureReason.canceled,
      );
      expect(
        await reasonFor(
          PlatformException(
            code: 'x',
            message: 'Biometric authentication error [10]: canceled',
          ),
        ),
        BiometricFailureReason.canceled,
      );
    });

    test('a lockout is not', () async {
      expect(
        await reasonFor(
          PlatformException(
            code: 'x',
            message: 'Biometric authentication error [7]: locked out',
          ),
        ),
        BiometricFailureReason.unavailable,
      );
    });
  });
}
