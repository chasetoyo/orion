import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/session_delta_controller.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/lap_times_screen.dart';
import 'package:orion/features/sessions/presentation/session_delta_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/delta_map_overlay.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  /// Lap 7 is quicker overall, and lap 3 owns the middle segment.
  setUp(() async {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Future<void> seed(String quality7) => store.seedLaps(sessionId, <ApiLap>[
    ApiLap.fromJson(
      lapJson(lapNumber: 3, id: 'lap-3', durationMs: 88940, quality: 'clean'),
    ),
    ApiLap.fromJson(
      lapJson(lapNumber: 7, id: 'lap-7', durationMs: 88412, quality: quality7),
    ),
  ]);

  Future<void> open(WidgetTester tester, {Object? segments}) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              <Object?>[],
              routes: <String, Object?>{
                '/segments': segments ?? segmentsJson(),
                '/delta': deltaJson()
                  ..['reference'] = <String, Object?>{
                    'lap_id': 'lap-3',
                    'lap_number': 3,
                    'session_id': sessionId,
                    'duration_ms': 88940,
                    'source': 'explicit',
                  },
              },
            ),
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const LapTimesScreen(sessionId: sessionId),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('each lap shows its segments, the quickest in purple', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await open(tester);

    final AppPalette palette = tester.element(find.text('S1')).palette;
    expect(colorOf(tester, '29.000'), palette.best); // lap 3's middle
    expect(colorOf(tester, '29.412'), palette.best); // lap 7's first
    expect(colorOf(tester, '30.000'), palette.ink);
    expect(find.text('+0.59'), findsOneWidget); // 30.000 against 29.412
  });

  testWidgets('a rejected lap holds no segment record', (
    WidgetTester tester,
  ) async {
    await seed('traffic');
    await open(tester);

    final AppPalette palette = tester.element(find.text('S1')).palette;
    expect(colorOf(tester, '29.412'), palette.inkMuted);
    expect(colorOf(tester, '30.000'), palette.best);
    // And with one clean lap left there is nothing to compare.
    expect(find.bySemanticsLabel('More options'), findsNothing);
  });

  testWidgets('a track with no segments keeps its lap times', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await open(
      tester,
      segments: <String, Object?>{
        'session_id': sessionId,
        'segment_count': 0,
        'segments': <Object?>[],
      },
    );
    expect(find.text('1:28.412'), findsOneWidget);
    expect(
      find.text('No splits or corners recorded for this layout.'),
      findsOneWidget,
    );
  });

  testWidgets('segments come to rest on whole columns', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await open(tester);

    final PageController columns = tester
        .widget<PageView>(find.byType(PageView))
        .controller!;
    await tester.timedDrag(
      find.byType(PageView),
      const Offset(-80, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(columns.page, closeTo(1, 0.02));
    expect(find.text('S3'), findsOneWidget);
  });

  testWidgets('tapping a segment opens that lap', (WidgetTester tester) async {
    await seed('clean');
    await open(tester);
    await tester.tap(find.text('29.412'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LapPlaybackScreen>(find.byType(LapPlaybackScreen))
          .lapNumber,
      7,
    );
  });

  testWidgets('comparing two laps opens that pair, segment by segment', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await store.seedSamples(sessionId, 7, <ApiTelemetrySample>[
      for (int i = 0; i < 9; i++)
        ApiTelemetrySample.fromJson(
          sampleJson(
            elapsedS: 300.0 + i,
            lat: 39.1 + i * 0.001,
            lng: -77.9,
            lapNumber: 7,
          ),
        ),
    ]);
    await open(tester);
    await tester.tap(find.bySemanticsLabel('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare two laps'));
    await tester.pumpAndSettle();
    // Each wheel lists both laps, over their times.
    expect(find.text('Lap 7'), findsNWidgets(2));
    expect(find.text('Against'), findsOneWidget);

    // Short of halfway to lap 3, it settles back on lap 7.
    final Finder wheel = find.byType(ListWheelScrollView).first;
    await tester.timedDrag(
      wheel,
      const Offset(0, 25),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    final FixedExtentScrollController wheelAt =
        tester.widget<ListWheelScrollView>(wheel).controller!
            as FixedExtentScrollController;
    expect(wheelAt.offset, closeTo(60, 1));

    // Lap 3 against itself can't be confirmed.
    await tester.timedDrag(
      wheel,
      const Offset(0, 60),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.text('Compare'), findsNothing);
    expect(find.text('Pick two different laps'), findsOneWidget);
    await tester.timedDrag(
      wheel,
      const Offset(0, -60),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();

    final Finder screen = find.byType(SessionDeltaScreen);
    expect(screen, findsOneWidget);
    final DeltaSelection selection = ProviderScope.containerOf(
      tester.element(screen),
    ).read(deltaSelectionProvider(sessionId));
    expect(selection.lapNumber, 7);
    expect(selection.reference, const DeltaReferenceChoice.lap(3));

    await tester.scrollUntilVisible(
      find.text('S3'),
      100,
      scrollable: find
          .descendant(of: screen, matching: find.byType(Scrollable))
          .first,
    );
    final AppPalette palette = tester.element(find.text('S1')).palette;
    expect(colorOf(tester, '−0.59'), palette.success);
    expect(colorOf(tester, '+0.50'), palette.danger);

    final Finder map = find.byType(DeltaMapOverlay);
    await tester.scrollUntilVisible(
      map,
      200,
      scrollable: find
          .descendant(of: screen, matching: find.byType(Scrollable))
          .first,
    );
    final DeltaMapOverlay lines = tester.widget<DeltaMapOverlay>(map);
    // Lap 7 as driven, start to finish; lap 3 has no telemetry here.
    expect(lines.path, hasLength(9));
    expect(lines.referencePath, hasLength(4));
  });
}
