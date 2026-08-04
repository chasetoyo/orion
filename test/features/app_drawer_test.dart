import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/shell/presentation/widgets/app_drawer.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';

import '../support/fake_auth_service.dart';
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

Widget _host(List<Object?> script) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(ScriptedHttpService(script)),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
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
  testWidgets('the header is the driver, not their login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(<Object?>[_userJson(), _profileJson()]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.text('Dale Fisher'), findsOneWidget);
    expect(find.text('apexhunter'), findsOneWidget);
    expect(find.byType(RlAvatar), findsOneWidget);
    // An email is an account credential, not an identity, and it made the menu
    // read like a settings page rather than the driver's own.
    expect(find.text('Signed in as driver@example.com'), findsNothing);
  });

  testWidgets('falls back to the email before the profile arrives', (
    WidgetTester tester,
  ) async {
    // The drawer opens at tracks with no signal, so the profile request may
    // never land. Showing nothing at all would be worse than showing which
    // account this is.
    await tester.pumpWidget(_host(<Object?>[]));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.text('driver@example.com'), findsOneWidget);
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.byType(RlAvatar), findsOneWidget);
  });
}
