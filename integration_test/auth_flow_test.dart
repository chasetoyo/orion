import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart'
    show EditableText, Scaffold, ScaffoldState;
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/presentation/email_verified_screen.dart';
import 'package:orion/features/auth/presentation/forgot_password_screen.dart';
import 'package:orion/features/auth/presentation/sign_in_screen.dart';
import 'package:orion/features/auth/presentation/sign_up_screen.dart';
import 'package:orion/features/auth/presentation/verify_email_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import 'support/live_server.dart';

/// The whole auth flow, end to end, on a real simulator:
/// validation → wrong password → forgot password → sign up → verify email
/// (including coming back to an unconfirmed account) → home → sign out →
/// sign in.
///
/// Runs against the fake auth service by default. With
/// `--dart-define-from-file=config/test.json` it runs against the Firebase
/// Auth emulator, and "opens the email" by following the link the emulator
/// recorded rather than flipping a flag. Screenshots land in
/// `build/screenshots/auth_*` when run through `flutter drive`.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // A fresh address every run: the emulator keeps accounts between runs.
  final String newEmail =
      'driver+${DateTime.now().millisecondsSinceEpoch}@example.com';
  const String newPassword = 'Orion-Test-9!';
  final String existingEmail = useLiveServer
      ? liveTestEmail
      : 'testuser@example.com';
  final String existingPassword = useLiveServer
      ? liveTestPassword
      : 'TestPass123!';

  late FakeAuthService fakeAuth;

  Future<void> boot(WidgetTester tester) async {
    fakeAuth = FakeAuthService(verifiedEmails: <String>{existingEmail});
    await pumpOrionApp(
      tester,
      signedIn: false,
      mock: <Override>[
        authServiceProvider.overrideWithValue(fakeAuth),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      ],
      always: <Override>[
        locationServiceProvider.overrideWithValue(FakeLocationService()),
      ],
    );
  }

  // --- helpers -------------------------------------------------------------

  Future<void> settleBriefly(WidgetTester tester) async {
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Pumps in real time until [finder] matches. `pumpAndSettle` can't be used
  /// once the verify screen is up: its dots and poll timer never settle.
  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
    bool gone = false,
  }) async {
    final Stopwatch clock = Stopwatch()..start();
    while (clock.elapsed < timeout) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty != gone) {
        // A route that has just arrived or left is still sliding.
        await settleBriefly(tester);
        return;
      }
    }
    fail('Timed out after $timeout waiting for $finder');
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settleBriefly(tester);
    await binding.takeScreenshot('auth_$name');
  }

  Future<void> type(WidgetTester tester, int field, String text) async {
    final Finder input = find.descendant(
      of: find.byType(RlTextField).at(field),
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, text);
    await tester.pump();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final Finder button = find.widgetWithText(RlButton, label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final Finder target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump();
  }

  Future<void> signOutFromHome(WidgetTester tester) async {
    final Finder scaffold = find
        .descendant(of: find.byType(HomeShell), matching: find.byType(Scaffold))
        .first;
    tester.state<ScaffoldState>(scaffold).openDrawer();
    await settleBriefly(tester);
    await tester.tap(find.text('Sign out').last);
    await settleBriefly(tester);
    // The confirmation sheet's own button.
    await tester.tap(find.text('Sign out').last);
    await waitFor(tester, find.byType(SignInScreen));
  }

  /// "Opens the email": follows the emulator's recorded link live, or flips the
  /// flag on the fake.
  Future<void> openEmail(String email, {required String type}) async {
    if (useLiveServer) {
      await authEmulator.openLatestLink(email, requestType: type);
    } else if (type == 'VERIFY_EMAIL') {
      fakeAuth.setEmailVerified(silently: true);
    }
  }

  // --- the flow ------------------------------------------------------------

  testWidgets('sign in, sign up, verify, sign out: the whole auth flow', (
    WidgetTester tester,
  ) async {
    await boot(tester);
    await waitFor(tester, find.byType(SignInScreen));
    await binding.convertFlutterSurfaceToImage();
    await shot(tester, '01_sign_in');

    // 1. Client-side validation, before any network.
    await tapButton(tester, 'Sign in');
    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter a password'), findsOneWidget);

    await type(tester, 0, 'not-an-email');
    await type(tester, 1, 'short');
    await tapButton(tester, 'Sign in');
    expect(
      find.text("That doesn't look like an email address"),
      findsOneWidget,
    );
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    await shot(tester, '02_sign_in_validation');

    // 2. Wrong password is refused, in place, with plain copy.
    await type(tester, 0, existingEmail);
    await type(tester, 1, 'definitely-wrong-1');
    if (!useLiveServer) {
      fakeAuth.nextFailure = const AuthFailure(
        AuthFailureReason.invalidCredentials,
      );
    }
    await tapButton(tester, 'Sign in');
    await waitFor(tester, find.text("That email and password don't match."));
    expect(find.byType(SignInScreen), findsOneWidget);
    await shot(tester, '03_sign_in_wrong_password');

    // 3. Forgot password, with the email carried across, then back.
    await tapText(tester, 'Forgot password?');
    await waitFor(tester, find.byType(ForgotPasswordScreen));
    await shot(tester, '04_forgot_password');
    await tapButton(tester, 'Send reset link');
    await waitFor(tester, find.text('Check your inbox'));
    expect(find.textContaining(existingEmail), findsWidgets);
    if (useLiveServer) {
      expect(
        await authEmulator.mailFor(
          existingEmail,
          requestType: 'PASSWORD_RESET',
        ),
        isNotEmpty,
        reason: 'the emulator should have recorded a reset email',
      );
    } else {
      expect(fakeAuth.calls, contains('reset:$existingEmail'));
    }
    await shot(tester, '05_reset_sent');
    await tester.tap(find.byType(RlButton).last);
    await waitFor(tester, find.byType(ForgotPasswordScreen), gone: true);

    // 4. Create an account: the mismatch is caught client-side.
    await tapText(tester, 'Create account');
    await waitFor(tester, find.byType(SignUpScreen));
    await type(tester, 0, newEmail);
    await type(tester, 1, newPassword);
    await type(tester, 2, 'Something-else-1');
    // A person has the keyboard fully up before they submit.
    await settleBriefly(tester);
    await tapButton(tester, 'Create account');
    expect(find.text("Passwords don't match"), findsOneWidget);
    await shot(tester, '06_sign_up_mismatch');

    // 5. ...and then a real sign-up lands on the confirmation screen, with the
    // confirmation email already sent.
    await type(tester, 2, newPassword);
    await tapButton(tester, 'Create account');
    await waitFor(tester, find.byType(VerifyEmailScreen));
    expect(find.textContaining(newEmail), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
    if (useLiveServer) {
      expect(
        await authEmulator.mailFor(newEmail, requestType: 'VERIFY_EMAIL'),
        isNotEmpty,
        reason: 'sign-up should have sent a confirmation email',
      );
    } else {
      expect(fakeAuth.calls, contains('sendEmailVerification'));
    }
    await shot(tester, '07_verify_email');

    // 6. Not confirmed yet: "Verify email" says so and stays put.
    await tapButton(tester, 'Verify email');
    await waitFor(
      tester,
      find.text('Not verified yet. Open the link, then try again.'),
    );
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    await shot(tester, '08_verify_not_yet');

    // 7. Leave for another account, then come back to this unconfirmed one:
    // sign-in must put it straight back on the confirmation screen.
    await tapButton(tester, 'Use a different account');
    await waitFor(tester, find.byType(SignInScreen));
    await type(tester, 0, newEmail);
    await type(tester, 1, newPassword);
    await tapButton(tester, 'Sign in');
    await waitFor(tester, find.byType(VerifyEmailScreen));
    expect(find.byType(HomeShell), findsNothing);

    // 8. Open the emailed link; the screen notices, says so, and Continue goes
    // into the app.
    await openEmail(newEmail, type: 'VERIFY_EMAIL');
    await tapButton(tester, 'Verify email');
    await waitFor(tester, find.byType(EmailVerifiedScreen));
    await shot(tester, '08b_email_verified');
    await tapButton(tester, 'Continue');
    await waitFor(tester, find.byType(HomeShell));
    await shot(tester, '09_home_after_verify');

    // 9. Sign out from the drawer, through the confirmation sheet.
    await signOutFromHome(tester);
    await shot(tester, '10_signed_out');

    // 10. The seeded, verified account signs straight into the app.
    await type(tester, 0, existingEmail);
    await type(tester, 1, existingPassword);
    await tapButton(tester, 'Sign in');
    await waitFor(tester, find.byType(HomeShell));
    await shot(tester, '11_home_existing_user');

    await signOutFromHome(tester);
  });
}
