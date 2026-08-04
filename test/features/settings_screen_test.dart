import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/features/settings/presentation/settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/links/link_providers.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_link_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

Widget _host() {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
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

    // The settings themselves live a level down — none of them are reachable
    // from the index.
    expect(find.text('Change password'), findsNothing);
    expect(find.text('driver@example.com'), findsNothing);
    expect(find.text('Legal Notice'), findsNothing);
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
