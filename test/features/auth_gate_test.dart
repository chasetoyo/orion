import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/features/auth/presentation/sign_in_screen.dart';
import 'package:orion/features/auth/presentation/sign_up_screen.dart';
import 'package:orion/features/auth/presentation/verify_email_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/features/settings/presentation/settings_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/analytics/analytics_providers.dart';
import 'package:orion/services/analytics/usage_sharing_controller.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/diagnostics/crash_reporter.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_sheet.dart';
import 'package:orion/widgets/rl_tab_bar.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_reporting.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

const AuthUser _driver = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

/// The signed-in tree, with just enough of the outside world stubbed to reach
/// a resting frame.
///
/// The shell opens on the lap timer, and the timer waits — it shows activity
/// until it knows both where the phone is and what is in the catalogue, which
/// is right, and which means an un-stubbed `pumpAndSettle` here never returns.
/// A location service that answers and an empty track store are what let these
/// tests ask their actual question, which is only ever which screen the gate
/// chose. Sign-out clears both stores, so they are also what keeps it off the
/// real database.
Widget _app(
  FakeAuthService auth, {
  FakeTrackStore? tracks,
  FakeAnalytics? analytics,
  FakeCrashReporter? crashes,
}) {
  return ProviderScope(
    overrides: <Override>[
      accountCheckProvider.overrideWith((_) => true),
      analyticsProvider.overrideWithValue(analytics ?? FakeAnalytics()),
      crashReporterProvider.overrideWithValue(crashes ?? FakeCrashReporter()),
      authServiceProvider.overrideWithValue(auth),
      keyValueStoreProvider.overrideWithValue(
        // Allowed, or the reports below would not be made.
        InMemoryKeyValueStore()
          ..setBool(UsageSharingController.storageKey, value: true),
      ),
      trackStoreProvider.overrideWithValue(tracks ?? FakeTrackStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
    ],
    child: const OrionApp(),
  );
}

void main() {
  testWidgets('shows the sign-in screen when nobody is signed in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(FakeAuthService()));
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('shows the home shell when a user is signed in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(FakeAuthService(initialUser: _driver)));
    await tester.pumpAndSettle();

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(RlTabBar), findsOneWidget);
  });

  testWidgets('swaps back to sign-in when the user signs out', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = FakeAuthService(initialUser: _driver);
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('reports follow the account, and let go of it at sign-out', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = FakeAuthService(initialUser: _driver);
    final FakeAnalytics analytics = FakeAnalytics();
    final FakeCrashReporter crashes = FakeCrashReporter();
    await tester.pumpWidget(_app(auth, analytics: analytics, crashes: crashes));
    await tester.pumpAndSettle();
    expect(analytics.screens, <String>['timer']);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(analytics.screens, <String>['timer', 'sign_in']);
    expect(analytics.users, <String?>['uid-1', null]);
    expect(crashes.users, <String?>['uid-1', null]);
  });

  testWidgets('clears the cached data when the session ends elsewhere', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = FakeAuthService(initialUser: _driver);
    final FakeTrackStore tracks = FakeTrackStore(<StoredTrack>[
      storedTrack(id: 'own', name: 'My lot', userId: 'uid-1'),
    ]);
    await tester.pumpWidget(_app(auth, tracks: tracks));
    await tester.pumpAndSettle();
    expect(await tracks.allTracks(), isNotEmpty);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(await tracks.allTracks(), isEmpty);
  });

  testWidgets(
    'reveals the verify-email screen right after sign-up, without a pop',
    (WidgetTester tester) async {
      await tester.pumpWidget(_app(FakeAuthService()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);

      final Finder fields = find.descendant(
        of: find.byType(SignUpScreen),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'driver@example.com');
      await tester.enterText(fields.at(1), 'password123');
      await tester.enterText(fields.at(2), 'password123');

      final Finder submit = find.widgetWithText(RlButton, 'Create account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      // Not `pumpAndSettle`: the confirmation screen's waiting dots breathe
      // for as long as it is open, so the tree never goes quiet once it lands.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    },
  );

  group('signing out from a pushed screen', () {
    /// Walks the route a driver actually takes: the tab header's settings
    /// avatar, the menu's Settings row, the Account row, and the sign-out row two screens deep.
    Future<void> openAccountSettings(WidgetTester tester) async {
      await tester.tap(find.byType(RlAvatar).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
    }

    testWidgets('the confirmation is a sheet, not a dialog', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_app(FakeAuthService(initialUser: _driver)));
      await tester.pumpAndSettle();

      await openAccountSettings(tester);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(RlSheet), findsOneWidget);
      // Nothing is waiting to upload, so there is nothing to reassure about.
      expect(find.textContaining('uploaded yet'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('confirming lands on sign-in, not on the screen behind it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_app(FakeAuthService(initialUser: _driver)));
      await tester.pumpAndSettle();

      await openAccountSettings(tester);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      // The sheet's confirm button, not the row still sitting behind it.
      await tester.tap(
        find.descendant(
          of: find.byType(RlSheet),
          matching: find.text('Sign out'),
        ),
      );
      await tester.pumpAndSettle();

      // The gate swapping the tree is not enough on its own: Account settings
      // and Settings were both pushed on top of it, and until the gate unwound
      // them the swap happened underneath a screen the driver was still
      // looking at.
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(AccountSettingsScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
    });
  });
}
