import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/features/settings/presentation/devices_settings_screen.dart';
import 'package:orion/features/shell/presentation/widgets/app_drawer.dart';
import 'package:orion/features/shell/presentation/widgets/tab_header.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_logo.dart';
import 'package:orion/widgets/rl_skeleton.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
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

Map<String, Object?> _social({int requests = 0}) => <String, Object?>{
  '/me/social': <String, Object?>{'requests': requests},
};

Widget _host(List<Object?> script, {ScriptedHttpService? http}) {
  return ProviderScope(
    overrides: <Override>[
      appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(
        http ?? ScriptedHttpService(script, routes: _social()),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const Scaffold(drawer: AppDrawer(), body: SizedBox()),
    ),
  );
}

void main() {
  testWidgets('the header names the driver and the account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(<Object?>[_userJson(), _profileJson()]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.text('Dale Fisher'), findsOneWidget);
    expect(find.byType(RlAvatar), findsOneWidget);
    // The email is an account credential, not an identity: not in the menu.
    expect(find.textContaining('driver@example.com'), findsNothing);
    expect(find.textContaining('Signed in as'), findsNothing);
    for (final String label in <String>[
      'Profile',
      'Devices',
      'Settings',
      'Sign out',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    for (final String label in <String>['GPS', 'OBD-II', 'Leaderboard']) {
      expect(find.text(label), findsNothing, reason: label);
    }
  });

  testWidgets('everything starts on one edge, with equal margins', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(<Object?>[_userJson(), _profileJson()]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    Finder glyph(RlGlyphs which) => find.byWidgetPredicate(
      (Widget widget) => widget is RlGlyph && widget.glyph == which,
    );

    final double edge = tester.getTopLeft(find.byType(RlAvatar)).dx;
    // The name is beside the photo, not under it.
    expect(
      tester.getCenter(find.text('Dale Fisher')).dy,
      tester.getCenter(find.byType(RlAvatar)).dy,
    );
    expect(tester.getTopLeft(find.byType(RlLogoMark)).dx, edge);
    for (final RlGlyphs icon in <RlGlyphs>[
      RlGlyphs.person,
      RlGlyphs.bluetooth,
      RlGlyphs.sliders,
      RlGlyphs.signOut,
    ]) {
      expect(tester.getTopLeft(glyph(icon)).dx, edge, reason: icon.name);
    }
    final double right = tester
        .getTopRight(glyph(RlGlyphs.chevronRight).first)
        .dx;
    expect(tester.getSize(find.byType(Drawer)).width - right, edge);

    final double labels = tester.getTopLeft(find.text('Profile')).dx;
    for (final String label in <String>[
      'Devices',
      'Settings',
      'Sign out',
      'Orion',
      'Version 1.2.3 (45)',
    ]) {
      expect(tester.getTopLeft(find.text(label)).dx, labels, reason: label);
    }
    expect(
      tester.getTopLeft(find.text('Orion')).dy,
      greaterThan(tester.getBottomLeft(find.text('Sign out')).dy),
    );
  });

  for (final String target in <String>['Profile', 'Dale Fisher']) {
    testWidgets('tapping "$target" opens the profile', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const <Object?>[],
          http: ScriptedHttpService(
            <Object?>[_userJson(), _profileJson()],
            routes: <String, Object?>{
              ..._social(),
              ApiEndpoints.myStats: const <String, Object?>{},
            },
          ),
        ),
      );
      tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
      await tester.pumpAndSettle();

      await tester.tap(find.text(target));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
    });
  }

  testWidgets('tapping "Devices" opens the devices page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(<Object?>[_userJson(), _profileJson()]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Devices'));
    // By time: the page's link dots can pulse for as long as it is open.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(DevicesSettingsScreen), findsOneWidget);
    expect(find.text('GPS'), findsOneWidget);
    expect(find.text('OBD-II'), findsOneWidget);
  });

  testWidgets('falls back to the email before the profile arrives', (
    WidgetTester tester,
  ) async {
    // The drawer opens at tracks with no signal, so the profile request may
    // never land. Showing nothing at all would be worse than a placeholder.
    await tester.pumpWidget(_host(<Object?>[]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.text('Your profile'), findsOneWidget);
    expect(find.byType(RlAvatar), findsOneWidget);
  });

  testWidgets('the tab header shows the initial the drawer does', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authServiceProvider.overrideWithValue(
            // Signed up by email: the auth provider's name is empty, not null.
            FakeAuthService(
              initialUser: const AuthUser(
                id: 'uid-1',
                email: 'testuser@example.com',
                displayName: '',
                isEmailVerified: true,
              ),
            ),
          ),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(<Object?>[
              _userJson(),
              const NotFoundFailure(),
            ]),
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const Scaffold(
            drawer: AppDrawer(),
            body: TabHeader(title: 'Sessions'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('T'), findsOneWidget);

    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('T'), findsNWidgets(2));
  });

  testWidgets('the header shows placeholders, not a stand-in value', (
    WidgetTester tester,
  ) async {
    // The bug: while the two requests were in flight the header rendered its
    // fallback — "Your profile" over the email address — and the driver
    // watched both get replaced by their real name a beat later. A stand-in
    // that looks like a value reads as a glitch; one that obviously isn't
    // costs nothing.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _userJson(),
      _profileJson(),
    ], routes: _social())..gate = Completer<void>();

    await tester.pumpWidget(_host(<Object?>[], http: http));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.byType(RlSkeleton), findsNWidgets(2));
    expect(find.text('Your profile'), findsNothing);
    expect(find.byType(RlAvatar), findsNothing);

    http.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(RlSkeleton), findsNothing);
    expect(find.text('Dale Fisher'), findsOneWidget);
  });

  testWidgets('an account with no profile keeps the fallback', (
    WidgetTester tester,
  ) async {
    // A resolved 404 is an answer, not a missing one — this account really has
    // no profile — so the fallback here is correct rather than a stand-in.
    await tester.pumpWidget(
      _host(<Object?>[_userJson(), const NotFoundFailure()]),
    );
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.byType(RlSkeleton), findsNothing);
    expect(find.text('Your profile'), findsOneWidget);
  });

  testWidgets('a follow request waiting shows on the way to the profile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        <Object?>[],
        http: ScriptedHttpService(<Object?>[
          _userJson(),
          _profileJson(),
        ], routes: _social(requests: 3)),
      ),
    );
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });
}
