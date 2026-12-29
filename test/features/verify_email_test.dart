import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/features/auth/application/email_verification_controller.dart';
import 'package:orion/features/auth/presentation/sign_in_screen.dart';
import 'package:orion/features/auth/presentation/verify_email_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/features/splash/splash_screen.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

const AuthUser _unconfirmed = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
);

/// Same stubs as `auth_gate_test`, for the same reason: confirming an email
/// lands on the shell, the shell opens on the lap timer, and the timer shows
/// activity until it knows where the phone is and what is in the catalogue —
/// which `pumpAndSettle` would wait for forever.
Widget _app(FakeAuthService auth) {
  return ProviderScope(
    overrides: <Override>[
      accountCheckProvider.overrideWith((_) => true),
      authServiceProvider.overrideWithValue(auth),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
    ],
    child: const OrionApp(),
  );
}

/// Lands on the confirmation screen and lets it finish arriving.
///
/// `pumpAndSettle` cannot be used once that screen is up: its waiting dots
/// breathe for as long as it is open, by design, so the tree never goes quiet.
Future<void> _pumpOntoVerify(WidgetTester tester) async {
  await tester.pump();
  while (find.byType(SplashScreen).evaluate().isNotEmpty) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('the gate', () {
    testWidgets('holds an unconfirmed account on the confirmation screen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_app(FakeAuthService(initialUser: _unconfirmed)));
      await _pumpOntoVerify(tester);

      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(find.byType(HomeShell), findsNothing);
    });

    testWidgets('progresses to the app when the email is confirmed', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
      await tester.pumpWidget(_app(auth));
      await _pumpOntoVerify(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      // The user opens the link in their inbox; the provider emits.
      auth.confirmEmail();
      await tester.pumpAndSettle();

      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsNothing);
    });

    testWidgets('leaving from the confirmation screen returns to sign-in', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
      await tester.pumpWidget(_app(auth));
      await _pumpOntoVerify(tester);

      await tester.tap(find.text('Use a different account'));
      await tester.pumpAndSettle();

      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('EmailVerificationController', () {
    late FakeAuthService auth;
    late ProviderContainer container;

    setUp(() {
      auth = FakeAuthService(initialUser: _unconfirmed);
      container = ProviderContainer(
        overrides: <Override>[authServiceProvider.overrideWithValue(auth)],
      );
      addTearDown(container.dispose);
    });

    EmailVerificationController controller() =>
        container.read(emailVerificationControllerProvider.notifier);

    EmailVerificationState state() =>
        container.read(emailVerificationControllerProvider);

    test('a manual check that finds nothing says so', () async {
      await controller().checkNow();

      expect(auth.calls, contains('refreshUser'));
      expect(state().checkedAndStillUnconfirmed, isTrue);
    });

    test('a manual check that succeeds does not report a problem', () async {
      auth.confirmEmail();

      await controller().checkNow();

      expect(state().checkedAndStillUnconfirmed, isFalse);
      expect(state().failure, isNull);
    });

    test('resending starts a cooldown', () async {
      expect(state().canResend, isTrue);

      await controller().resend();

      expect(auth.calls, contains('sendEmailVerification'));
      expect(state().justResent, isTrue);
      expect(
        state().resendCooldown,
        EmailVerificationController.resendCooldown,
      );
      expect(state().canResend, isFalse);
    });

    test('a failed resend surfaces the failure and stays resendable', () async {
      auth.nextFailure = const AuthFailure(AuthFailureReason.tooManyRequests);

      await controller().resend();

      expect(state().failure, isA<AuthFailure>());
      expect(state().canResend, isTrue);
    });

    test('a user-initiated check reports its failure', () async {
      auth.nextFailure = const NetworkFailure();

      await controller().checkNow();

      expect(state().failure, isA<NetworkFailure>());
    });
  });

  group('polling', () {
    testWidgets('asks the provider again while the screen stays open', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
      await tester.pumpWidget(_app(auth));
      await _pumpOntoVerify(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      final int before = auth.calls
          .where((String call) => call == 'refreshUser')
          .length;

      // Advance past one poll interval. `pumpAndSettle` would spin forever
      // here — the waiting indicator animates continuously by design.
      await tester.pump(EmailVerificationController.pollInterval);
      await tester.pump();

      final int after = auth.calls
          .where((String call) => call == 'refreshUser')
          .length;
      expect(after, greaterThan(before));
    });

    testWidgets('a confirmation found by polling moves the user on', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
      await tester.pumpWidget(_app(auth));
      await _pumpOntoVerify(tester);

      // Confirmed out of band, exactly as clicking the emailed link does.
      auth.setEmailVerified(silently: true);
      await tester.pump(EmailVerificationController.pollInterval);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(HomeShell), findsOneWidget);
    });
  });
}
