import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/session_gg_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_notice.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  Widget host(Object? ggResponse) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{'/analysis/gg': ggResponse},
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionGgScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('an aligned session reports its fit quality', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(ggJson()));
    await tester.pumpAndSettle();

    expect(find.byType(GgPlot), findsOneWidget);
    expect(find.text('Axes aligned to the car (78% fit).'), findsOneWidget);
    // Opens on the weakest direction.
    await tester.scrollUntilVisible(find.text('Your least used grip.'), 200);
    expect(find.text('Braking + left'), findsOneWidget);

    // The plot is square and takes the width, so the figures under it start
    // below the fold on a phone-sized viewport.
    await tester.scrollUntilVisible(find.text('Roundness'), 200);
    await tester.pumpAndSettle();

    // Roundness is the same 0-1 figure the Control score reads, so the picture
    // and the number cannot disagree.
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('1.18g'), findsOneWidget);
  });

  testWidgets('an unaligned session shows its plot with no warning', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(ggJson(aligned: false)));
    await tester.pumpAndSettle();

    expect(find.byType(RlNotice), findsNothing);
    expect(find.byType(GgPlot), findsOneWidget);
    expect(find.textContaining('Axes aligned to the car'), findsNothing);
    // The directions aren't the car's, so none can be named.
    expect(find.textContaining('Tap a wedge'), findsNothing);
    await tester.tap(find.byType(GgPlot));
    await tester.pumpAndSettle();
    expect(find.textContaining('of driving time'), findsNothing);
  });

  testWidgets('an envelope without a peak shows no peak rather than 0.00g', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(ggJson()..['peak_g'] = 0.0));
    await tester.pumpAndSettle();

    expect(find.byType(GgPlot), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Peak'), 200);
    expect(find.text('0.00g'), findsNothing);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('no usable friction circle is an empty state, not an error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(<String, Object?>{
        'session_id': sessionId,
        'aligned': false,
        'peak_g': 0.0,
        'roundness': 0.0,
        'sectors': <Object?>[],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('No cornering data'), findsOneWidget);
    expect(find.byType(GgPlot), findsNothing);
  });
}
