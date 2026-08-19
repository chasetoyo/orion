import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/features/profile/presentation/widgets/profile_chip.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/features/settings/presentation/settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_link_service.dart';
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

Widget _host() {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
      ),
      linkServiceProvider.overrideWithValue(FakeLinkService()),
      appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const SettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('lists the four groups and nothing configurable', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    for (final String label in <String>[
      'Appearance',
      'Recording',
      'Account',
      'About',
    ]) {
      expect(find.text(label), findsOneWidget);
    }

    // A row's name is the whole row. The blurb under each one described the
    // page it led to, which is what the page itself is for.
    expect(find.text('Theme and units'), findsNothing);
    expect(find.text('Version and legal'), findsNothing);

    // The settings themselves live a level down — none of them are reachable
    // from the index.
    expect(find.text('Change password'), findsNothing);
    expect(find.text('driver@example.com'), findsNothing);
    expect(find.text('Legal Notice'), findsNothing);
  });

  testWidgets('the driver sits above the settings and leads to their profile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Dale Fisher'), findsOneWidget);
    expect(find.text('@apexhunter'), findsOneWidget);

    await tester.tap(find.byType(ProfileChip));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('appearance opens its own page', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(find.byType(AppearanceSettingsScreen), findsOneWidget);
  });

  testWidgets('account opens its own page', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountSettingsScreen), findsOneWidget);
  });

  testWidgets('about opens its own page', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutSettingsScreen), findsOneWidget);
  });
}
