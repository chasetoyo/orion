import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/presentation/forgot_password_screen.dart';
import 'package:orion/features/auth/presentation/sign_in_screen.dart';
import 'package:orion/features/auth/presentation/sign_up_screen.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_notice.dart';

import '../support/fake_auth_service.dart';

/// While an answer is on its way the driver stays on the form, and gets it back
/// when the wait is over.
void main() {
  late FakeAuthService auth;
  late Completer<void> gate;

  // Not in `setUp`, which runs outside the test's own clock.
  Future<void> open(WidgetTester tester) async {
    auth = FakeAuthService();
    gate = Completer<void>();
    auth
      ..authGate = gate
      ..resetGate = gate;
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authServiceProvider.overrideWithValue(auth),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: const OrionApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> follow(WidgetTester tester, String link) async {
    await tester.ensureVisible(find.text(link));
    await tester.tap(find.text(link));
    await tester.pumpAndSettle();
  }

  /// Fills the form on [screen] and submits it into a server that is down.
  Future<void> submit(WidgetTester tester, Type screen) async {
    final Finder fields = find.descendant(
      of: find.byType(screen),
      matching: find.byType(EditableText),
    );
    await tester.enterText(fields.at(0), 'driver@example.com');
    for (int i = 1; i < fields.evaluate().length; i++) {
      await tester.enterText(fields.at(i), 'password1');
    }
    auth.nextFailure = const TimeoutFailure();
    final Finder button = find.descendant(
      of: find.byType(screen),
      matching: find.byWidgetPredicate(
        (Widget w) =>
            w is RlButton &&
            w.variant == RlButtonVariant.primary &&
            w.onPressed != null,
      ),
    );
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> answer(WidgetTester tester) async {
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(RlNotice), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  }

  testWidgets('sign-in', (WidgetTester tester) async {
    await open(tester);
    await submit(tester, SignInScreen);

    for (final String link in <String>['Forgot password?', 'Create account']) {
      await tester.tap(find.text(link), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byType(ForgotPasswordScreen), findsNothing);
    expect(find.byType(SignUpScreen), findsNothing);

    await answer(tester);
    await follow(tester, 'Forgot password?');
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('sign-up', (WidgetTester tester) async {
    await open(tester);
    await follow(tester, 'Create account');
    await submit(tester, SignUpScreen);

    await tester.tap(find.bySemanticsLabel('Back'), warnIfMissed: false);
    await systemBack(tester);
    expect(find.byType(SignUpScreen), findsOneWidget);

    await answer(tester);
    await systemBack(tester);
    expect(find.byType(SignUpScreen), findsNothing);
  });

  testWidgets('password reset', (WidgetTester tester) async {
    await open(tester);
    await follow(tester, 'Forgot password?');
    await submit(tester, ForgotPasswordScreen);

    await tester.tap(find.bySemanticsLabel('Back'), warnIfMissed: false);
    await systemBack(tester);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await answer(tester);
    await systemBack(tester);
    expect(find.byType(ForgotPasswordScreen), findsNothing);
  });
}
