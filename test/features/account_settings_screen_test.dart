import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/media/media_providers.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_bluetooth_service.dart';
import '../support/fake_profile_photo_store.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

const Map<String, Object?> _backendUser = <String, Object?>{
  'id': 'user-1',
  'firebase_auth_id': 'uid-1',
};

Widget _host({FakeAuthService? auth, ScriptedHttpService? http}) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        auth ?? FakeAuthService(initialUser: _user),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      httpServiceProvider.overrideWithValue(
        http ?? ScriptedHttpService(<Object?>[]),
      ),
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      bluetoothServiceProvider.overrideWithValue(FakeBluetoothService()),
      profilePhotoStoreProvider.overrideWithValue(FakeProfilePhotoStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const AccountSettingsScreen(),
    ),
  );
}

/// Taps the button by that label inside the currently open sheet — several
/// confirm sheets reuse a row's own label as their confirm action, so a plain
/// `find.text` would also match the row still sitting behind the sheet.
Future<void> _tapInSheet(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(RlSheet), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the signed-in email', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('driver@example.com'), findsOneWidget);
  });

  group('change password', () {
    testWidgets('sends a reset link to the signed-in email', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user);
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();

      expect(auth.calls, contains('reset:driver@example.com'));
      expect(find.text('Check your inbox'), findsOneWidget);
      expect(
        find.text(
          'We sent a link to driver@example.com to set a new password.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a second press while the first is in flight is ignored', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user);
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      // Two presses inside one frame, which is what an impatient tap on a row
      // that shows nothing back actually looks like: the request had not
      // returned, so the screen used to send a second mail and stack a second
      // sheet behind the first.
      await tester.tap(find.text('Change password'));
      await tester.tap(find.text('Change password'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(
        auth.calls.where((String call) => call.startsWith('reset:')).length,
        1,
      );
      expect(find.text('Check your inbox'), findsOneWidget);
    });

    testWidgets('a failure shows its own description', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user)
        ..nextFailure = const NetworkFailure();
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();

      expect(find.text('Check your network and try again.'), findsOneWidget);
    });
  });

  group('delete account', () {
    late FakeAuthService auth;
    setUp(() => auth = FakeAuthService(initialUser: _user));

    Future<void> confirm(WidgetTester tester, ScriptedHttpService http) async {
      await tester.pumpWidget(_host(auth: auth, http: http));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'Delete account');
    }

    testWidgets('asks for confirmation before deleting anything', (
      WidgetTester tester,
    ) async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      await tester.pumpWidget(_host(auth: auth, http: http));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your account?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(http.paths, isEmpty);
      expect(auth.currentUser, isNotNull);
    });

    testWidgets('confirming deletes it on the server and signs out', (
      WidgetTester tester,
    ) async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _backendUser,
        null,
      ]);
      await confirm(tester, http);

      expect(http.paths, <String>[
        ApiEndpoints.currentUser,
        ApiEndpoints.user('user-1'),
      ]);
      expect(http.writes.last.method, 'DELETE');
      expect(auth.currentUser, isNull);
    });

    testWidgets('a failure is reported and changes nothing', (
      WidgetTester tester,
    ) async {
      await confirm(
        tester,
        ScriptedHttpService(<Object?>[_backendUser, const NetworkFailure()]),
      );

      expect(find.text('Check your network and try again.'), findsOneWidget);
      expect(auth.currentUser, isNotNull);
    });

    testWidgets('an account that is already gone is signed out', (
      WidgetTester tester,
    ) async {
      await confirm(
        tester,
        ScriptedHttpService(<Object?>[const NotFoundFailure()]),
      );

      expect(auth.currentUser, isNull);
    });
  });
}
