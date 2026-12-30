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
import 'package:orion/widgets/rl_notice.dart';

import '../support/fake_auth_service.dart';

/// A warning belongs to the form that earned it, and goes when the driver
/// leaves that form.
void main() {
  late FakeAuthService auth;

  setUp(() => auth = FakeAuthService());

  Future<void> tapText(WidgetTester tester, String text) async {
    final Finder target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openRejectedSignIn(WidgetTester tester) async {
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
    await tester.enterText(
      find.byType(EditableText).at(0),
      'driver@example.com',
    );
    await tester.enterText(find.byType(EditableText).at(1), 'wrong123');
    auth.nextFailure = const AuthFailure(AuthFailureReason.invalidCredentials);
    await tapText(tester, 'Sign in');
    expect(find.byType(RlNotice), findsOneWidget);
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  }

  testWidgets('a rejected sign-in does not follow to forgot password', (
    WidgetTester tester,
  ) async {
    await openRejectedSignIn(tester);

    await tapText(tester, 'Forgot password?');

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.byType(RlNotice, skipOffstage: false), findsNothing);
  });

  testWidgets('a rejected sign-in does not follow to create account', (
    WidgetTester tester,
  ) async {
    await openRejectedSignIn(tester);

    await tapText(tester, 'Create account');

    expect(find.byType(SignUpScreen), findsOneWidget);
    expect(find.byType(RlNotice, skipOffstage: false), findsNothing);
  });

  testWidgets('a failed reset clears on typing and stays off sign-in', (
    WidgetTester tester,
  ) async {
    await openRejectedSignIn(tester);
    await tapText(tester, 'Forgot password?');

    auth.nextFailure = const NetworkFailure();
    await tester.showKeyboard(find.byType(EditableText));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(RlNotice), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'other@example.com');
    await tester.pumpAndSettle();
    expect(find.byType(RlNotice), findsNothing);

    auth.nextFailure = const NetworkFailure();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(RlNotice), findsOneWidget);

    await goBack(tester);
    expect(find.byType(RlNotice), findsNothing);
  });
}
