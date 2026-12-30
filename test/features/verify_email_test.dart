import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/features/auth/application/email_verification_controller.dart';
import 'package:orion/features/auth/application/resend_wait.dart';
import 'package:orion/features/auth/presentation/email_verified_screen.dart';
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
Widget _app(FakeAuthService auth, {DateTime Function()? clock}) {
  return ProviderScope(
    overrides: <Override>[
      accountCheckProvider.overrideWith((_) => true),
      authServiceProvider.overrideWithValue(auth),
      if (clock != null) resendClockProvider.overrideWithValue(clock),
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
      expect(find.byType(EmailVerifiedScreen), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsNothing);
      expect(find.byType(HomeShell), findsNothing);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(EmailVerifiedScreen), findsNothing);
    });

    testWidgets('a verified driver can go back to sign-in instead', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
      await tester.pumpWidget(_app(auth));
      await _pumpOntoVerify(tester);
      auth.confirmEmail();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back to sign in'));
      await tester.pumpAndSettle();

      expect(auth.calls, contains('signOut'));
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('an account that was already verified skips that screen', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(
        verifiedEmails: <String>{'driver@example.com'},
      );
      await tester.pumpWidget(_app(auth));
      await tester.pumpAndSettle();

      await auth.signIn(email: 'driver@example.com', password: 'password1');
      await tester.pumpAndSettle();

      expect(find.byType(HomeShell), findsOneWidget);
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

  testWidgets('the resend link counts down, across leaving the screen', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = FakeAuthService(initialUser: _unconfirmed);
    await tester.pumpWidget(_app(auth, clock: tester.binding.clock.now));
    await _pumpOntoVerify(tester);

    await tester.tap(find.text('send it again.'));
    await tester.pump();
    expect(find.textContaining('again in 60s'), findsOneWidget);
    expect(find.text('send it again.'), findsNothing);

    await tester.pump(const Duration(seconds: 18));
    expect(find.textContaining('again in 42s'), findsOneWidget);

    await tester.tap(find.text('Use a different account'));
    await tester.pumpAndSettle();
    await auth.signIn(email: 'driver@example.com', password: 'password1');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.text('send it again.'), findsNothing);

    await tester.pump(const Duration(seconds: 60));
    await tester.pump();
    expect(find.text('send it again.'), findsOneWidget);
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

    test(
      'a poll answered late leaves the button and its notice alone',
      () async {
        // Watched, as the screen does, or it is disposed between the waits.
        container.listen(emailVerificationControllerProvider, (_, _) {});
        final Completer<void> poll = Completer<void>();
        final Completer<void> press = Completer<void>();
        auth.refreshGate = poll;
        controller().didChangeAppLifecycleState(AppLifecycleState.resumed);
        expect(state().isChecking, isFalse);

        auth.refreshGate = press;
        final Future<void> checking = controller().checkNow();
        poll.complete();
        await pumpEventQueue();
        expect(state().isChecking, isTrue);

        press.complete();
        await checking;
        controller().didChangeAppLifecycleState(AppLifecycleState.resumed);
        await pumpEventQueue();
        expect(state().isChecking, isFalse);
        expect(state().checkedAndStillUnconfirmed, isTrue);
      },
    );

    test('a manual check that succeeds does not report a problem', () async {
      auth.confirmEmail();

      await controller().checkNow();

      expect(state().checkedAndStillUnconfirmed, isFalse);
      expect(state().failure, isNull);
    });

    Duration wait() => container.read(
      resendWaitProvider(
        SentEmail(EmailKind.verification, 'driver@example.com'),
      ),
    );

    int sends() => auth.calls
        .where((String call) => call == 'sendEmailVerification')
        .length;

    test('resending starts the wait, and a second tap sends nothing', () async {
      expect(wait(), Duration.zero);

      await controller().resend();
      await controller().resend();

      expect(sends(), 1);
      expect(wait(), ResendWaitController.wait);
    });

    test('a failed resend surfaces the failure and stays resendable', () async {
      auth.nextFailure = const AuthFailure(AuthFailureReason.tooManyRequests);

      await controller().resend();

      expect(state().failure, isA<AuthFailure>());
      expect(wait(), Duration.zero);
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

      expect(find.byType(EmailVerifiedScreen), findsOneWidget);
    });
  });
}
