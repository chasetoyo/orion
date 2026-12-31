import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/lap_times_screen.dart';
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

  Future<void> open(
    WidgetTester tester, {
    Object? segments,
    Map<String, Object?>? routes,
  }) async {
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
              routes:
                  routes ??
                  <String, Object?>{'/segments': segments ?? segmentsJson()},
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

  testWidgets('a cell is the best time in purple or the gap to it', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await open(tester);

    final AppPalette palette = tester.element(find.text('S1')).palette;
    expect(colorOf(tester, '+0.59'), palette.ink); // lap 3: 30.000 to 29.412
    expect(find.text('30.00'), findsNothing);
    expect(find.text('+0.50'), findsOneWidget); // lap 7's middle
    expect(find.text('29.41'), findsOneWidget);
    expect(colorOf(tester, '29.41'), palette.best);
  });

  testWidgets('the optimal lap leads, over the times it is made of', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());
    await seed('clean');
    await open(tester);

    expect(find.text('1:26.94'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Optimal lap')).dy,
      lessThan(tester.getTopLeft(find.text('Lap 3')).dy),
    );
    // Once in its row, once on the lap that set it.
    expect(find.text('29.41'), findsNWidgets(2));
  });

  testWidgets('out and in laps are not listed', (WidgetTester tester) async {
    await store.seedLaps(sessionId, <ApiLap>[
      for (final (int n, int ms, String quality) in <(int, int, String)>[
        (0, 120000, 'out'),
        (3, 88940, 'clean'),
        (4, 95000, 'incident'),
        (7, 130000, 'in'),
        (8, 0, 'unclassified'),
      ])
        ApiLap.fromJson(
          lapJson(lapNumber: n, id: 'l$n', durationMs: ms, quality: quality),
        ),
    ]);
    await open(tester);

    expect(find.text('Lap 3'), findsOneWidget);
    expect(find.text('Lap 4 · Incident'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Lap 3')).dx,
      tester.getTopLeft(find.text('Lap 4 · Incident')).dx,
    );
    for (final int hidden in <int>[0, 7, 8]) {
      expect(find.textContaining('Lap $hidden'), findsNothing);
    }
  });

  testWidgets('a rejected lap holds no segment record', (
    WidgetTester tester,
  ) async {
    await seed('traffic');
    await open(tester);

    final AppPalette palette = tester.element(find.text('S1')).palette;
    // Lap 7 was quicker here, but its gap is only dimmed context.
    expect(colorOf(tester, '−0.59'), palette.inkMuted);
    expect(colorOf(tester, '30.00'), palette.best);
  });

  testWidgets('segments that ran together are one figure and hold no best', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    final Map<String, Object?> segments = segmentsJson();
    // Lap 7 lost the GPS at the first boundary. Its 58.91 s through both is
    // quicker than lap 3's 59.00 s.
    (segments['segments']! as List<Object?>).removeWhere(
      (Object? s) => switch (s) {
        {'lap_number': 7, 'segment_index': 0 || 1} => true,
        _ => false,
      },
    );
    await open(tester, segments: segments);

    final AppPalette palette = tester.element(find.text('S1')).palette;
    final Finder together = find.text('S1 and S2 together');
    expect(together, findsOneWidget);
    expect(find.text('−0.09'), findsOneWidget);
    expect(find.textContaining('the GPS cut out'), findsOneWidget);
    // Between the two columns, not in one of them.
    expect(
      tester.getCenter(together).dx,
      closeTo(
        (tester.getCenter(find.text('S1')).dx +
                tester.getCenter(find.text('S2')).dx) /
            2,
        1,
      ),
    );
    expect(colorOf(tester, '30.00'), palette.best);
    expect(colorOf(tester, '29.00'), palette.best);
    expect(find.text('—'), findsNothing);

    // The lap still opens from there.
    await tester.tap(find.text('−0.09'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LapPlaybackScreen>(find.byType(LapPlaybackScreen))
          .lapNumber,
      7,
    );
  });

  testWidgets('a table with every segment timed has no note', (
    WidgetTester tester,
  ) async {
    await seed('clean');
    await open(tester);
    expect(find.textContaining('the GPS cut out'), findsNothing);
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
    expect(find.text('1:28.41'), findsOneWidget);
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
    await tester.tap(find.text('29.41'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LapPlaybackScreen>(find.byType(LapPlaybackScreen))
          .lapNumber,
      7,
    );
  });

  testWidgets('a lap that does not count says why, then plays', (
    WidgetTester tester,
  ) async {
    await seed('traffic');
    await open(tester);
    await tester.tap(find.text('Lap 7 · Traffic'));
    await tester.pumpAndSettle();
    expect(find.byType(LapPlaybackScreen), findsNothing);
    await tester.tap(find.text('Play lap'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LapPlaybackScreen>(find.byType(LapPlaybackScreen))
          .lapNumber,
      7,
    );
  });

  testWidgets('laps that failed to load can be asked for again', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> routes = <String, Object?>{
      '/laps': const ServerFailure(statusCode: 500),
      '/segments': segmentsJson(),
    };
    await open(tester, routes: routes);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Please try again.'), findsOneWidget);

    routes['/laps'] = <Object?>[
      lapJson(lapNumber: 3, id: 'lap-3', durationMs: 88940, quality: 'clean'),
    ];
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong'), findsNothing);
    expect(find.textContaining('1:28.9'), findsWidgets);
  });
}
