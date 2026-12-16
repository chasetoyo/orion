import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/devices/presentation/devices_screen.dart';
import 'package:orion/features/history/presentation/history_screen.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/features/settings/presentation/devices_settings_screen.dart';
import 'package:orion/features/settings/presentation/settings_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_icon_button.dart';

import '../test/support/fake_app_info_service.dart';
import '../test/support/fake_auth_service.dart';
import '../test/support/fake_link_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import '../test/support/scripted_http_service.dart';
import 'support/live_server.dart';

/// The side menu and everything behind it: profile, settings and its pages,
/// and the account actions. Mocked by default; screenshots land in
/// `$SCREENSHOT_DIR` when run through `flutter drive`.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeAuthService auth;
  late FakeLinkService links;

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    // The engine renders in real time; give it a beat to draw the last frame.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await binding.takeScreenshot(name);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(RlIconButton).first);
    await tester.pumpAndSettle();
  }

  Future<void> openDrawer(WidgetTester tester) async {
    await tester.tap(find.byType(RlAvatar).first);
    await tester.pumpAndSettle();
  }

  Future<void> launch(WidgetTester tester, {bool withProfile = true}) async {
    auth = FakeAuthService(
      initialUser: const AuthUser(
        id: 'uid-1',
        email: 'chase@example.com',
        displayName: 'Chase Toyo',
        isEmailVerified: true,
      ),
    );
    links = FakeLinkService();
    await pumpOrionApp(
      tester,
      mock: <Override>[
        authServiceProvider.overrideWithValue(auth),
        linkServiceProvider.overrideWithValue(links),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              ApiEndpoints.currentUser: <String, Object?>{
                'id': 'user-uuid',
                'firebase_auth_id': 'uid-1',
              },
              ApiEndpoints.profileOf('user-uuid'): <String, Object?>{
                'id': 'profile-uuid',
                'user_id': 'user-uuid',
                'username': 'chasetoyo',
                'first_name': 'Chase',
                'last_name': 'Toyo',
                'gender': 'male',
                'height_cm': 178,
                'weight_kg': 78,
                'birthday': '1994-03-14',
              },
              ApiEndpoints.devices: <Object?>[],
              ApiEndpoints.tracks: <String, Object?>{},
              ApiEndpoints.sessions: <String, Object?>{},
              ApiEndpoints.sessionChanges: <String, Object?>{},
            },
          ),
        ),
        appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      ],
      always: <Override>[
        locationServiceProvider.overrideWithValue(FakeLocationService()),
      ],
    );
    await binding.convertFlutterSurfaceToImage();
    expect(find.byType(HomeShell), findsOneWidget);
  }

  testWidgets('drawer lists the destinations and leads to each', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await openDrawer(tester);
    await shot(tester, 'menu_01_drawer');

    expect(find.text('Chase Toyo'), findsOneWidget);
    expect(find.textContaining('chase@example.com'), findsNothing);
    for (final String label in <String>[
      'Profile',
      'Devices',
      'Leaderboard',
      'Settings',
      'Sign out',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Coming soon'), findsOneWidget);

    // Devices opens its own screen and comes back to the tab.
    await tester.tap(find.text('Devices'));
    await tester.pump(const Duration(milliseconds: 900));
    await binding.takeScreenshot('menu_00_devices');
    expect(find.byType(DevicesScreen), findsOneWidget);
    await tester.tap(find.byType(RlIconButton).first);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    await openDrawer(tester);

    // Leaderboard is a placeholder: a tap changes nothing.
    await tester.tap(find.text('Leaderboard'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byType(HomeShell), findsOneWidget);

    // The identity block is a second door to the profile.
    await tester.tap(find.text('Chase Toyo'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('profile shows the driver and reaches their bests', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Profile'));
    await shot(tester, 'menu_02_profile');

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('@chasetoyo'), findsOneWidget);
    expect(find.text('Demographics'), findsOneWidget);
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('Driving'), findsOneWidget);

    await tester.tap(find.text('Your bests'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);

    // Back to the profile, then back out of it to the tab it was opened from.
    await back(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(HomeShell), findsOneWidget);
  });

  testWidgets('settings pages open, change what they say, and come back', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Settings'));
    await shot(tester, 'menu_03_settings');

    expect(find.byType(SettingsScreen), findsOneWidget);
    for (final String label in <String>[
      'Appearance',
      'Recording',
      'Account',
      'About',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // The driver lives in the menu, not on this page.
    expect(find.text('@chasetoyo'), findsNothing);

    // Appearance: a choice moves the tick and survives leaving the page.
    await tester.tap(find.text('Appearance'));
    await shot(tester, 'menu_04_appearance');
    expect(find.byType(AppearanceSettingsScreen), findsOneWidget);
    await tester.tap(find.text('Metric'));
    await tester.pumpAndSettle();
    await back(tester);
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await shot(tester, 'menu_05_appearance_dark');
    await tester.tap(find.text('Match system'));
    await tester.pumpAndSettle();
    await back(tester);

    // Recording leads to the GPS and OBD hub.
    // Its link dots pulse for as long as they are on screen, so this page
    // never settles: advance by time instead.
    await tester.tap(find.text('Recording'));
    await tester.pump(const Duration(milliseconds: 600));
    await binding.takeScreenshot('menu_06_recording');
    expect(find.byType(DevicesSettingsScreen), findsOneWidget);
    await tester.tap(find.byType(RlIconButton).first);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    // About: the build, and links that leave the app.
    await tester.tap(find.text('About'));
    await shot(tester, 'menu_07_about');
    expect(find.byType(AboutSettingsScreen), findsOneWidget);
    expect(find.text('V1.2.3-45'), findsOneWidget);
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(links.opened, hasLength(1));
    await back(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('account actions confirm before they act', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await shot(tester, 'menu_08_account');

    expect(find.byType(AccountSettingsScreen), findsOneWidget);
    expect(find.text('chase@example.com'), findsOneWidget);

    // Change password: one mail, one sheet, and Done closes it.
    await tester.tap(find.text('Change password'));
    await shot(tester, 'menu_09_password_sent');
    expect(find.text('Check your inbox'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Check your inbox'), findsNothing);

    // Delete: Cancel leaves the account alone.
    await tester.tap(find.text('Delete account'));
    await shot(tester, 'menu_10_delete_sheet');
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountSettingsScreen), findsOneWidget);
    expect(auth.currentUser, isNotNull);

    // Sign out: Cancel keeps the session, confirming ends it.
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNotNull);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('signing out from the drawer ends the session', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Sign out'));
    await shot(tester, 'menu_11_signout_sheet');
    expect(find.text('Sign out?'), findsOneWidget);

    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(find.byType(HomeShell), findsNothing);
  });
}
