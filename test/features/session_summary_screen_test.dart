import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/storage/key_value_store.dart';
import 'package:raceline/core/storage/storage_providers.dart';
import 'package:raceline/core/theme/app_theme.dart';
import 'package:raceline/features/sessions/presentation/lap_playback_screen.dart';
import 'package:raceline/features/sessions/presentation/session_summary_screen.dart';
import 'package:raceline/features/sessions/presentation/widgets/rating_radar.dart';
import 'package:raceline/l10n/generated/app_strings.dart';
import 'package:raceline/services/api/models/api_session.dart';
import 'package:raceline/services/database/database_providers.dart';
import 'package:raceline/services/database/drift/app_database.dart';
import 'package:raceline/services/database/drift/drift_session_store.dart';
import 'package:raceline/services/database/session_store.dart';
import 'package:raceline/services/http/http_providers.dart';
import 'package:raceline/widgets/rl_stat_tile.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late AppDatabase database;
  late SessionStore store;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    addTearDown(database.close);
  });

  // A real DriftSessionStore against AppDatabase.memory(), not a fake — the
  // providers under test (sessionLapsProvider, sessionOptimalLapProvider)
  // depend on genuine store semantics (a lap-cache miss falling through to
  // the network, samples accumulating per lap) that a hand-rolled fake would
  // have to reimplement anyway. Pre-seeding through the store's own upsert
  // methods means every case starts from a cache hit, so the scripted HTTP
  // service is only ever a safety net, matching the rest of the suite.
  Widget host({String id = sessionId, ScriptedHttpService? http}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        httpServiceProvider.overrideWithValue(
          http ?? ScriptedHttpService(<Object?>[]),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: SessionSummaryScreen(sessionId: id),
      ),
    );
  }

  testWidgets('a scored session shows the rating radar and stat tiles', (
    WidgetTester tester,
  ) async {
    await store.upsertSessions(<ApiSession>[session()]);
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.byType(RatingRadar), findsOneWidget);
    expect(find.text('7.6'), findsOneWidget); // overall score

    final List<RlStatTile> tiles = tester
        .widgetList<RlStatTile>(find.byType(RlStatTile))
        .toList();
    expect(tiles, hasLength(4));
    expect(tiles[0].value, '1:28.412'); // best lap
    expect(tiles[1].value, '8'); // lap count
    expect(tiles[2].value, '12:01.840'); // total time
    expect(tiles[3].value, '118 mph'); // top speed
  });

  testWidgets('an unscored session shows the scoring-in-progress state', (
    WidgetTester tester,
  ) async {
    await store.upsertSessions(<ApiSession>[session()]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
    expect(find.byType(RatingRadar), findsNothing);
  });

  testWidgets('the best lap is tinted best and the worst is tinted danger', (
    WidgetTester tester,
  ) async {
    await store.upsertSessions(<ApiSession>[session()]);
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
      ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2', durationMs: 95000)),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('Lap 1')).palette;
    expect(tester.widget<Text>(find.text('Lap 1')).style?.color, palette.best);
    expect(
      tester.widget<Text>(find.text('Lap 2')).style?.color,
      palette.danger,
    );
  });

  testWidgets(
    'the optimal lap row appears once two laps have cached samples',
    (WidgetTester tester) async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000)),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000)),
      ]);
      for (final int lap in <int>[1, 2]) {
        await store.upsertSamples(sessionId, lap, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: lap),
          ),
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 90, lat: 39.24, lng: -77.96, lapNumber: lap),
          ),
        ]);
      }

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('Optimal lap'), findsOneWidget);
    },
  );

  testWidgets(
    'the optimal lap row is absent with fewer than two sampled laps',
    (WidgetTester tester) async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000)),
      ]);

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('Optimal lap'), findsNothing);
    },
  );

  testWidgets('tapping a closed lap pushes lap playback', (
    WidgetTester tester,
  ) async {
    await store.upsertSessions(<ApiSession>[session()]);
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lap 1'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsOneWidget);
  });

  testWidgets('an unclosed lap is shown but is not tappable', (
    WidgetTester tester,
  ) async {
    await store.upsertSessions(<ApiSession>[session()]);
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1')), // no duration
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lap 1'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
  });
}
