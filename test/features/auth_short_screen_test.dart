import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

/// A small phone with the keyboard up leaves the form about one field of
/// room. A validation error that lands below that field must be scrolled into
/// view, not left under the pinned footer.
void main() {
  testWidgets('sign-up shows its validation error with the keyboard up', (
    WidgetTester tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 640)
      ..viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          accountCheckProvider.overrideWith((_) => true),
          authServiceProvider.overrideWithValue(FakeAuthService()),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          sessionStoreProvider.overrideWithValue(FakeSessionStore()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
        ],
        child: const OrionApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    Future<void> type(int field, String text) => tester.enterText(
      find.descendant(
        of: find.byType(RlTextField).at(field),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await type(0, 'driver@example.com');
    await type(1, 'Orion-Test-9!');
    await type(2, 'Something-else-1');

    // Done on the keyboard, from the last field: the way a driver submits
    // with the keyboard up, and with that field sitting at the bottom edge of
    // the room that's left, so an error under it has nowhere to appear.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final Rect error = tester.getRect(find.text("Passwords don't match"));
    final Rect footer = tester.getRect(find.text('Already have an account?'));
    expect(
      error.bottom,
      lessThanOrEqualTo(footer.top),
      reason: 'the error is hidden behind the footer',
    );
    expect(error.top, greaterThanOrEqualTo(0));
  });
}
