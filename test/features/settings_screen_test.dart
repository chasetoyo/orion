import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/core/storage/key_value_store.dart';
import 'package:raceline/core/storage/storage_providers.dart';
import 'package:raceline/core/theme/app_theme.dart';
import 'package:raceline/features/settings/presentation/settings_screen.dart';
import 'package:raceline/l10n/generated/app_strings.dart';
import 'package:raceline/services/app_info/app_info_providers.dart';
import 'package:raceline/services/auth/auth_providers.dart';
import 'package:raceline/services/auth/auth_user.dart';
import 'package:raceline/services/links/link_providers.dart';
import 'package:raceline/widgets/rl_sheet.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_link_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

Widget _host({
  FakeAuthService? auth,
  FakeLinkService? links,
  AuthUser? user = _user,
}) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        auth ?? FakeAuthService(initialUser: user),
      ),
      linkServiceProvider.overrideWithValue(links ?? FakeLinkService()),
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

  testWidgets('shows the app name and version once it loads', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('RaceLine'), 200);
    await tester.pumpAndSettle();
    expect(find.text('RaceLine'), findsOneWidget);
    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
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
      final FakeAuthService auth = FakeAuthService(initialUser: _user)
        ..nextFailure = const AuthFailure(
          AuthFailureReason.requiresRecentLogin,
        );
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

  group('about', () {
    testWidgets('each row opens its own URL', (WidgetTester tester) async {
      final FakeLinkService links = FakeLinkService();
      await tester.pumpWidget(_host(links: links));
      await tester.pumpAndSettle();

      for (final String label in <String>[
        'Legal Notice',
        'Terms of Service',
        'Privacy Policy',
        'California Privacy Notice',
      ]) {
        await tester.scrollUntilVisible(find.text(label), 200);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      expect(links.opened, hasLength(4));
      expect(
        links.opened.map((Uri uri) => uri.toString()),
        <String>[
          'https://example.com/legal-notice',
          'https://example.com/terms',
          'https://example.com/privacy',
          'https://example.com/privacy/california',
        ],
      );
    });

    testWidgets('a link that fails to open says so', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(links: FakeLinkService(succeeds: false)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Legal Notice'), 200);
      await tester.tap(find.text('Legal Notice'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't open that link."), findsOneWidget);
    });
  });
}
