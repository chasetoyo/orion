import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/app.dart';
import 'package:raceline/core/storage/key_value_store.dart';
import 'package:raceline/core/storage/storage_providers.dart';
import 'package:raceline/features/auth/presentation/sign_in_screen.dart';
import 'package:raceline/features/shell/presentation/home_shell.dart';
import 'package:raceline/services/auth/auth_providers.dart';
import 'package:raceline/services/auth/auth_user.dart';
import 'package:raceline/widgets/rl_icon_button.dart';
import 'package:raceline/widgets/rl_sheet.dart';
import 'package:raceline/widgets/rl_tab_bar.dart';

import '../support/fake_auth_service.dart';

Widget _app(FakeAuthService auth) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(auth),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: const RaceLineApp(),
  );
}

void main() {
  testWidgets('shows the sign-in screen when nobody is signed in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(FakeAuthService()));
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('shows the home shell when a user is signed in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        FakeAuthService(
          initialUser: const AuthUser(
            id: 'uid-1',
            email: 'driver@example.com',
            isEmailVerified: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(RlTabBar), findsOneWidget);
  });

  testWidgets('swaps back to sign-in when the user signs out', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = FakeAuthService(
      initialUser: const AuthUser(
            id: 'uid-1',
            email: 'driver@example.com',
            isEmailVerified: true,
          ),
    );
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('sign-out confirmation is a sheet, not a dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        FakeAuthService(
          initialUser: const AuthUser(
            id: 'uid-1',
            email: 'driver@example.com',
            isEmailVerified: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open the drawer from the title bar's hamburger.
    await tester.tap(find.byType(RlMenuIcon));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.byType(RlSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });
}
