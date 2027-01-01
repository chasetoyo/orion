import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/application/pause_when_stopped_controller.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/features/settings/presentation/circuit_settings_screen.dart';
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
  testWidgets('lists the groups and nothing configurable', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    for (final String label in <String>[
      'Appearance',
      'Circuit sessions',
      'Account',
      'Privacy',
      'Report a problem',
      'About',
    ]) {
      expect(find.text(label), findsOneWidget);
    }

    // The design gives each row a one-line blurb under its name.
    expect(find.text('Theme and units'), findsOneWidget);
    expect(find.text('Version and legal'), findsOneWidget);

    // Devices are the menu's.
    expect(find.text('Devices'), findsNothing);

    // The settings themselves live a level down — none of them are reachable
    // from the index.
    expect(find.text('Change password'), findsNothing);
    expect(find.text('driver@example.com'), findsNothing);
    expect(find.text('Legal Notice'), findsNothing);
  });

  testWidgets('the driver is not repeated here', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    // Who is driving is the menu's Profile; settings is only configuration.
    expect(find.text('Dale Fisher'), findsNothing);
    expect(find.text('@apexhunter'), findsNothing);
  });

  testWidgets('appearance opens its own page', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(find.byType(AppearanceSettingsScreen), findsOneWidget);
  });

  testWidgets('circuit sessions turns the pause off', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Circuit sessions'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(CircuitSettingsScreen)),
    );
    expect(container.read(pauseWhenStoppedProvider), isTrue);

    await tester.tap(find.text('Pause when stopped'));
    await tester.pumpAndSettle();
    expect(container.read(pauseWhenStoppedProvider), isFalse);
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
