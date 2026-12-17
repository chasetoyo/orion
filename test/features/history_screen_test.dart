import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/history/presentation/history_screen.dart';
import 'package:orion/features/history/presentation/progress_screen.dart';
import 'package:orion/features/history/presentation/widgets/progress_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  Widget host({
    required Object? bests,
    Object? progress,
    Widget home = const HistoryScreen(),
  }) {
    return ProviderScope(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              '/me/bests': bests,
              '/me/progress': progress,
            },
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: home,
      ),
    );
  }

  testWidgets('the shelf renders a row without four more requests', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        bests: <String, Object?>{
          'bests': <Map<String, Object?>>[personalBestJson()],
        },
      ),
    );
    await tester.pumpAndSettle();

    // Track, layout and vehicle names all come joined in with the best.
    expect(find.text('Summit Point'), findsOneWidget);
    expect(find.text('Main Circuit · Miata'), findsOneWidget);
    expect(find.text('1:28.412'), findsOneWidget);
  });

  testWidgets('a best set without a vehicle is named, not left blank', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        bests: <String, Object?>{
          'bests': <Map<String, Object?>>[personalBestJson(withVehicle: false)],
        },
      ),
    );
    await tester.pumpAndSettle();

    // A category of its own rather than missing data: a lap in an unknown car
    // is not comparable to one in a known car.
    expect(find.text('Main Circuit · No vehicle recorded'), findsOneWidget);
  });

  testWidgets('an empty shelf is an invitation, not an error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(bests: <String, Object?>{'bests': <Object?>[]}),
    );
    await tester.pumpAndSettle();

    expect(find.text('No personal bests yet'), findsOneWidget);
  });

  testWidgets('progress leads with the improvement figure', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        bests: <String, Object?>{'bests': <Object?>[]},
        progress: progressJson(),
        home: const ProgressScreen(
          trackConfigId: trackConfigId,
          vehicleId: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProgressChart), findsOneWidget);
    expect(
      find.text('1.24s faster than your first session here'),
      findsOneWidget,
    );
    expect(find.text('1:28.412'), findsWidgets); // personal best
  });

  testWidgets('one session has no direction, and does not claim zero', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> single = progressJson()
      ..remove('improvement_ms')
      ..['points'] = <Object?>[
        (progressJson()['points']! as List<Object?>).first,
      ];

    await tester.pumpWidget(
      host(
        bests: <String, Object?>{'bests': <Object?>[]},
        progress: single,
        home: const ProgressScreen(
          trackConfigId: trackConfigId,
          vehicleId: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // `improvement_ms` is null with one session, and null is not zero: "0.00s
    // faster" would claim a plateau nobody has demonstrated.
    expect(
      find.text('One session so far. A second one gives this a direction.'),
      findsOneWidget,
    );
    expect(find.textContaining('faster than your first'), findsNothing);
  });

  testWidgets('no plottable session says why, in terms of clean laps', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        bests: <String, Object?>{'bests': <Object?>[]},
        progress: <String, Object?>{
          'track_config_id': trackConfigId,
          'points': <Object?>[],
        },
        home: const ProgressScreen(
          trackConfigId: trackConfigId,
          vehicleId: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nothing to plot yet'), findsOneWidget);
    expect(find.textContaining('Sessions with a clean lap'), findsOneWidget);
  });
}
