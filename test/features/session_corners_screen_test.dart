import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/session_corners_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  Widget host(Object? cornersResponse) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{'/corners': cornersResponse},
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionCornersScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('corners are ranked in mph, never converted to seconds', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(sessionCornersJson()));
    await tester.pumpAndSettle();

    // "You're 4 mph down in T3" changes the next lap. "You're 0.2s down in T3"
    // is a diagnosis with nothing attached to it, and the backend ranks by
    // apex speed precisely so the app can say the first.
    expect(find.text('4 mph down'), findsOneWidget);
    expect(find.textContaining('s down'), findsNothing);

    expect(find.text('46 mph'), findsOneWidget); // best apex
    expect(find.text('42 mph'), findsOneWidget); // typical apex
    // Corner indices are zero-based on the wire; a driver counts from one.
    expect(find.text('Corner 3'), findsOneWidget);
  });

  testWidgets('the brake point pairs best against typical', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(sessionCornersJson()));
    await tester.pumpAndSettle();

    // brake_point_m counts metres BEFORE the apex, so braking at 104 m where
    // the typical lap brakes at 120 m is a *later* brake point. Getting this
    // backwards would tell a driver to do the opposite of what worked.
    expect(find.textContaining('later on your best lap'), findsOneWidget);
    expect(find.textContaining('earlier on your best lap'), findsNothing);
  });

  testWidgets('a layout with no corners says so about the track', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(<String, Object?>{
        'session_id': sessionId,
        'corner_count': 0,
        'corners': <Object?>[],
        'summaries': <Object?>[],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not available at this track'), findsOneWidget);
    expect(find.textContaining('no corners recorded'), findsOneWidget);
    expect(find.text('Something went wrong'), findsNothing);
  });
}
