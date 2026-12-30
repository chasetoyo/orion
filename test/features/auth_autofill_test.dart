import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/presentation/verify_email_screen.dart';
import 'package:orion/services/auth/auth_providers.dart';

import '../support/fake_auth_service.dart';

/// Password managers see each form as one login, and are asked to save it only
/// once it has worked.
void main() {
  late FakeAuthService auth;

  setUp(() => auth = FakeAuthService());

  Future<void> open(WidgetTester tester) async {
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

  Future<void> tapText(WidgetTester tester, String text) async {
    final Finder target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  List<List<String>> hints(WidgetTester tester) => tester
      .widgetList<EditableText>(find.byType(EditableText))
      .map((EditableText field) => field.autofillHints!.toList())
      .toList();

  /// What the platform was told to do with the typed login, in order.
  List<bool> saves(WidgetTester tester) => tester.testTextInput.log
      .where((MethodCall c) => c.method == 'TextInput.finishAutofillContext')
      .map((MethodCall c) => c.arguments as bool)
      .toList();

  Future<void> submitSignIn(WidgetTester tester) async {
    await tester.enterText(
      find.byType(EditableText).at(0),
      'driver@example.com',
    );
    await tester.enterText(find.byType(EditableText).at(1), 'Orion-Test-9!');
    await tester.tap(find.text('Sign in').last);
    // Not pumpAndSettle: the confirmation screen polls, so it never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('sign-in is one login: email and password', (
    WidgetTester tester,
  ) async {
    await open(tester);

    expect(hints(tester), <List<String>>[
      <String>[AutofillHints.username, AutofillHints.email],
      <String>[AutofillHints.password],
    ]);
    final AutofillGroupState group = tester.state(find.byType(AutofillGroup));
    expect(group.autofillClients, hasLength(2));
  });

  testWidgets('create account asks for a new password', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapText(tester, 'Create account');

    expect(hints(tester), <List<String>>[
      <String>[AutofillHints.username, AutofillHints.email],
      <String>[AutofillHints.newPassword],
      <String>[AutofillHints.newPassword],
    ]);
  });

  testWidgets('forgot password takes the saved email', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapText(tester, 'Forgot password?');

    expect(hints(tester), <List<String>>[
      <String>[AutofillHints.username, AutofillHints.email],
    ]);
  });

  testWidgets('a login that worked is saved before the form goes', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await submitSignIn(tester);

    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(saves(tester).first, isTrue);
  });

  testWidgets('a rejected login is not saved', (WidgetTester tester) async {
    await open(tester);
    auth.nextFailure = const AuthFailure(AuthFailureReason.invalidCredentials);
    await submitSignIn(tester);

    expect(saves(tester), isNot(contains(true)));
  });
}
