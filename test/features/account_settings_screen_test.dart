import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/account_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_auth_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

Widget _host({FakeAuthService? auth}) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        auth ?? FakeAuthService(initialUser: _user),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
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

      expect(
        find.text('No connection. Check your network and try again.'),
        findsOneWidget,
      );
    });
  });

  group('delete account', () {
    testWidgets('asks for confirmation before deleting anything', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user);
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();

      expect(find.text('Delete your account?'), findsOneWidget);
      expect(auth.calls, isNot(contains('deleteAccount')));

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(auth.calls, isNot(contains('deleteAccount')));
    });

    testWidgets('confirming deletes the account and signs it out', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user);
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();

      await _tapInSheet(tester, 'Delete account');

      expect(auth.calls, contains('deleteAccount'));
      expect(auth.currentUser, isNull);
    });

    testWidgets('a session that is too old explains what to do', (
      WidgetTester tester,
    ) async {
      final FakeAuthService auth = FakeAuthService(
        initialUser: _user,
      )..nextFailure = const AuthFailure(AuthFailureReason.requiresRecentLogin);
      await tester.pumpWidget(_host(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'Delete account');

      expect(
        find.text('For your security, sign out and back in, then try again.'),
        findsOneWidget,
      );
      // The account is still there — the failure only reported itself.
      expect(auth.currentUser, isNotNull);
    });
  });
}
