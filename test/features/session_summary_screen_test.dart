import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/rating_radar.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_stat_tile.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Widget host({ScriptedHttpService? http}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        // sessionSummaryFetchProvider fires on every open where the store
        // doesn't already have a summary — a "still computing" response
        // keeps that a no-op rather than an error for every test that isn't
        // specifically about a scored session (which never issues the
        // request at all, since the store already has one).
        httpServiceProvider.overrideWithValue(
          http ?? ScriptedHttpService(<Object?>[summaryComputingJson]),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: SessionSummaryScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('a scored session shows the rating radar and stat tiles', (
    WidgetTester tester,
  ) async {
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
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
    expect(find.byType(RatingRadar), findsNothing);
  });

  testWidgets('an untimed session says it will never be scored', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        configName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // "Check back shortly" would be a wait that never ends: nothing scores a
    // free drive, so the empty state has to say so rather than imply a delay.
    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.text('No lap scoring'), findsOneWidget);
    expect(find.textContaining('free drive isn\'t timed'), findsOneWidget);
  });

  testWidgets('the fastest lap is green and the slowest is red', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
      ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2', durationMs: 95000)),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('Lap 1')).palette;
    // Green, not the purple the mini-sector strip uses: this row is the time
    // to beat, not a delta against one.
    expect(
      tester.widget<Text>(find.text('Lap 1')).style?.color,
      palette.success,
    );
    expect(
      tester.widget<Text>(find.text('Lap 1')).style?.color,
      isNot(palette.best),
    );
    expect(
      tester.widget<Text>(find.text('Lap 2')).style?.color,
      palette.danger,
    );
  });

  testWidgets('the optimal lap row appears once two laps have cached samples', (
    WidgetTester tester,
  ) async {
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
  });

  testWidgets(
    'the optimal lap row is absent with fewer than two sampled laps',
    (WidgetTester tester) async {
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
