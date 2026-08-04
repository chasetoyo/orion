import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/profile/presentation/profile_editor_screen.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_spinner.dart';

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
  'gender': 'male',
  'height_cm': 177.8,
  'weight_kg': 72.5748,
};

Widget _host(ScriptedHttpService http, {UnitSystem? units}) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(http),
      keyValueStoreProvider.overrideWithValue(
        InMemoryKeyValueStore()
          ..setString('settings.units', (units ?? UnitSystem.imperial).name),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      // The real route rather than a bare body: the edit affordance lives in
      // the title bar that `route()` supplies, so a hand-rolled host would be
      // testing a screen the app never shows.
      onGenerateRoute: (RouteSettings _) => ProfileScreen.route(),
    ),
  );
}

/// Opens the editor and scrolls [row] into view — the measurement rows sit
/// below the fold at the default test viewport size.
Future<void> _openEditorAt(WidgetTester tester, String row) async {
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();

  await tester.dragUntilVisible(
    find.text(row),
    find.byType(ListView),
    const Offset(0, -120),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text(row));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a 404 offers to create a profile instead of showing an error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ScriptedHttpService(<Object?>[_userJson(), const NotFoundFailure()]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(find.text('Set up your profile'), findsOneWidget);
    expect(find.text('Create profile'), findsOneWidget);
  });

  testWidgets('the create action opens the editor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ScriptedHttpService(<Object?>[_userJson(), const NotFoundFailure()]),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditorScreen), findsOneWidget);
    // Create, not edit — there is no profile behind it.
    expect(find.text('Create profile'), findsWidgets);
  });

  testWidgets(
    'nothing to edit means no pencil competing with the empty state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          ScriptedHttpService(<Object?>[_userJson(), const NotFoundFailure()]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.edit_outlined), findsNothing);
    },
  );

  testWidgets('the pencil opens the editor', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditorScreen), findsOneWidget);
  });

  testWidgets('tapping a field opens the editor', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Weight'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditorScreen), findsOneWidget);
  });

  testWidgets('an existing profile is shown', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dale Fisher'), findsOneWidget);
    expect(find.text('@apexhunter'), findsOneWidget);
    expect(find.byType(RlAvatar), findsOneWidget);
  });

  testWidgets('measurements read in imperial by default', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    expect(find.text('5′ 10″'), findsOneWidget);
    expect(find.text('160 lb'), findsOneWidget);
  });

  testWidgets('measurements follow the metric preference', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
        units: UnitSystem.metric,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('178 cm'), findsOneWidget);
    expect(find.text('73 kg'), findsOneWidget);
  });

  testWidgets('a real failure shows a retry rather than an empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ScriptedHttpService(<Object?>[
          _userJson(),
          const ServerFailure(statusCode: 500),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('the height row opens two spinners in imperial', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    await _openEditorAt(tester, 'Height');

    expect(find.byType(RlSpinner), findsNWidgets(2));
    expect(find.text('ft'), findsOneWidget);
    expect(find.text('in'), findsOneWidget);
  });

  testWidgets('the height row opens one spinner in metric', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ScriptedHttpService(<Object?>[_userJson(), _profileJson()]),
        units: UnitSystem.metric,
      ),
    );
    await tester.pumpAndSettle();

    await _openEditorAt(tester, 'Height');

    expect(find.byType(RlSpinner), findsOneWidget);
    expect(find.text('cm'), findsOneWidget);
  });

  testWidgets('the birthday spinner offers three columns', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(ScriptedHttpService(<Object?>[_userJson(), _profileJson()])),
    );
    await tester.pumpAndSettle();

    await _openEditorAt(tester, 'Birthday');

    expect(find.byType(RlSpinner), findsNWidgets(3));
  });
}
