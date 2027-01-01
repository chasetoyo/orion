import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/summary/summary_routes.dart';
import 'package:orion/features/sessions/presentation/time_lost_screen.dart';
import 'package:orion/features/sessions/presentation/turns_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/loss_curve.dart';
import 'package:orion/features/sessions/presentation/widgets/screen_explanation.dart';
import 'package:orion/features/sessions/presentation/widgets/track_parts_map.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_scrubber.dart';

import '../support/driven_laps.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  final Circuit circuit = Circuit();

  /// How much of its speed each lap gives away in which turn. Turn 4 costs
  /// the most: lap 4 is quickest through it and lap 5 is the usual one.
  const Map<int, Map<int, double>> driven = <int, Map<int, double>>{
    1: <int, double>{1: 0.10, 2: 0.10, 4: 0.12},
    2: <int, double>{2: 0.14, 4: 0.10},
    3: <int, double>{1: 0.02, 4: 0.12, 5: 0.05},
    4: <int, double>{2: 0.12, 3: 0.04},
    5: <int, double>{4: 0.11, 6: 0.06},
  };
  const List<double> cuts = <double>[0, 0.3, 0.7, 1];

  int msTo(int lap, double share) =>
      (circuit.secondsTo(circuit.lengthM * share, driven[lap]!) * 1000).round();

  Future<void> open(
    WidgetTester tester,
    Route<void> route, {
    double everyS = 0.1,
    bool withCorners = true,
    bool withSegments = true,
    Set<(int, int)> untimed = const <(int, int)>{},
    Size size = const Size(402, 874),
    double textScale = 1,
    ThemeData? theme,
    Map<String, Object?>? summary,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeSessionStore store = FakeSessionStore(<StoredSession>[
      storedSession(id: sessionId, trackConfigId: 'circuit'),
    ]);
    if (summary != null) {
      await store.upsertSummary(sessionId, ApiSessionSummary.fromJson(summary));
    }
    await store.seedLaps(sessionId, <ApiLap>[
      for (final int lap in driven.keys)
        ApiLap.fromJson(
          lapJson(
            lapNumber: lap,
            id: 'l$lap',
            durationMs: msTo(lap, 1),
            quality: 'clean',
          ),
        ),
    ]);
    for (final int lap in driven.keys) {
      await store.seedSamples(sessionId, lap, <ApiTelemetrySample>[
        for (final StoredSample s in circuit.lap(
          lap,
          slow: driven[lap]!,
          startS: lap * 100,
          everyS: everyS,
        ))
          ApiTelemetrySample.fromJson(
            sampleJson(
              elapsedS: s.elapsedS,
              lat: s.lat,
              lng: s.lng,
              lapNumber: lap,
              speedMph: s.speedMph,
            ),
          ),
      ]);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          trackStoreProvider.overrideWithValue(
            FakeTrackStore(<StoredTrack>[
              storedTrack(
                id: 'track',
                name: 'Summit Point',
                configs: <StoredTrackConfig>[
                  circuit.config(withCorners: withCorners),
                ],
              ),
            ]),
          ),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              <Object?>[],
              routes: <String, Object?>{
                '/segments': <String, Object?>{
                  'session_id': sessionId,
                  'segment_count': withSegments ? 3 : 0,
                  'segments': <Object?>[
                    if (withSegments)
                      for (final int lap in driven.keys)
                        for (int i = 0; i < 3; i++)
                          if (!untimed.contains((lap, i)))
                            <String, Object?>{
                              'lap_number': lap,
                              'segment_index': i,
                              'entry_offset_ms': msTo(lap, cuts[i]),
                              'duration_ms':
                                  msTo(lap, cuts[i + 1]) - msTo(lap, cuts[i]),
                            },
                  ],
                },
                '/corners': <String, Object?>{
                  'session_id': sessionId,
                  'corners': <Object?>[
                    for (final (int lap, double slowest) in <(int, double)>[
                      (4, 52),
                      (5, 46),
                    ])
                      <String, Object?>{
                        'lap_number': lap,
                        'corner_index': 3,
                        'entry_speed_mph': 90,
                        'apex_distance_m': circuit.metresOf(
                          Circuit.apexShare(4),
                        ),
                        'min_speed_mph': slowest,
                        'exit_speed_mph': 75,
                      },
                  ],
                },
              },
            ),
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
        ],
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: MaterialApp(
            theme: theme ?? AppTheme.light(),
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            onGenerateRoute: (_) => route,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Every number after a plus on screen, in hundredths.
  int gaps(WidgetTester tester) => <int>[
    for (final Text t in tester.widgetList<Text>(find.textContaining('+')))
      (double.parse(t.data!) * 100).round(),
  ].fold(0, (int a, int b) => a + b);

  group('Time lost', () {
    testWidgets('opens on the best lap, and a bar shows another', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.timeLost(sessionId));
      expect(find.byType(TimeLostScreen), findsOneWidget);
      final int best = driven.keys.reduce(
        (int a, int b) => msTo(a, 1) <= msTo(b, 1) ? a : b,
      );
      expect(find.text('Lap $best lost'), findsOneWidget);
      expect(find.byType(LossCurve), findsOneWidget);
      expect(find.text('Time lost per lap'), findsOneWidget);
      expect(find.text('Time lost along the lap'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(RegExp('^Lap 1 lost')));
      await tester.pumpAndSettle();
      expect(find.text('Lap 1 lost'), findsOneWidget);
      expect(find.text('Lap $best lost'), findsNothing);
    });

    testWidgets('the printed gaps add up to the printed loss', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.timeLost(sessionId));
      for (final int lap in driven.keys) {
        await tester.tap(find.bySemanticsLabel(RegExp('^Lap $lap lost')));
        await tester.pumpAndSettle();
        final String loss = tester
            .widgetList<Text>(find.textContaining(RegExp(r'^\d+\.\d\ds$')))
            .single
            .data!;
        final int shown = (double.parse(loss.replaceAll('s', '')) * 100)
            .round();
        // Truncating three sectors and one lap can still differ by a couple.
        expect(gaps(tester), closeTo(shown, 2), reason: 'lap $lap');
      }
    });

    testWidgets('the info button says how it is measured', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.timeLost(sessionId));
      await tester.tap(find.byType(ExplanationButton));
      await tester.pumpAndSettle();
      expect(find.text('How it’s measured'), findsOneWidget);
    });

    testWidgets('sectors either side of a dropout are shown together', (
      WidgetTester tester,
    ) async {
      await open(
        tester,
        SummaryRoutes.timeLost(sessionId),
        untimed: <(int, int)>{(1, 1), (1, 2)},
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Lap 1 lost')));
      await tester.pumpAndSettle();
      expect(find.text('Sector 1'), findsOneWidget);
      expect(find.text('Sectors 2 and 3 together'), findsOneWidget);
      expect(find.textContaining('best times add up to'), findsOneWidget);
      expect(find.textContaining('Not timed'), findsNothing);
    });

    testWidgets('a layout without sectors says so', (
      WidgetTester tester,
    ) async {
      await open(
        tester,
        SummaryRoutes.timeLost(sessionId),
        withSegments: false,
      );
      expect(find.text('No sectors to compare'), findsOneWidget);
    });
  });

  group('Turns', () {
    testWidgets('opens on the costliest', (WidgetTester tester) async {
      await open(tester, SummaryRoutes.turns(sessionId));
      expect(find.byType(TurnsScreen), findsOneWidget);
      expect(find.text('Turn 4'), findsOneWidget);
      expect(find.text('46 mph'), findsOneWidget); // usual
      expect(find.text('52 mph'), findsOneWidget); // quickest
      expect(find.textContaining('Your quickest pass '), findsOneWidget);
      expect(find.text('Speed, mph'), findsOneWidget);
      expect(find.text('Time lost per turn'), findsOneWidget);
      expect(find.textContaining('carried 6 mph more'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^Turn 2,')));
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);
      // Perseus has no speeds for these laps here.
      expect(find.text('—'), findsNWidgets(6));

      // Their positions still say where to open the replay.
      await tester.ensureVisible(find.text('See your line'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See your line'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<RlScrubber>(find.byType(RlScrubber).first).progress,
        greaterThan(0.05),
      );
    });

    testWidgets('the parts of a turn add up to what it cost', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.turns(sessionId));
      int hundredths(Text t) =>
          (double.parse(t.data!.replaceAll('s', '').replaceAll('−', '-')) * 100)
              .round();
      for (int turn = 1; turn <= 6; turn++) {
        await tester.tap(find.bySemanticsLabel(RegExp('^Turn $turn,')));
        await tester.pumpAndSettle();
        final List<int> shown = <int>[
          for (final Text t in tester.widgetList<Text>(
            find.textContaining(RegExp(r'^[+−]?\d+\.\d\ds$')),
          ))
            hundredths(t),
        ];
        expect(shown, hasLength(4), reason: 'turn $turn');
        expect(shown[1] + shown[2] + shown[3], shown[0], reason: 'turn $turn');
      }
    });

    testWidgets('See your line opens both laps at that turn, paused', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.turns(sessionId));
      await tester.ensureVisible(find.text('See your line'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See your line'));
      await tester.pumpAndSettle();
      final LapPlaybackScreen playback = tester.widget(
        find.byType(LapPlaybackScreen),
      );
      expect(playback.lapNumber, 5);
      expect(playback.compareWith, (sessionId: sessionId, lapNumber: 4));
      expect(playback.turn, 4);
      expect(find.text('Turn 4'), findsWidgets);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      final double at = tester
          .widget<RlScrubber>(find.byType(RlScrubber).first)
          .progress;

      expect(at, greaterThan(0));
    });

    testWidgets('phone GPS is too rough for one turn, and says so', (
      WidgetTester tester,
    ) async {
      await open(tester, SummaryRoutes.turns(sessionId), everyS: 1);
      expect(find.text('No turns to compare'), findsOneWidget);
      expect(find.text('See your line'), findsNothing);
    });

    testWidgets('a layout without turns says so', (WidgetTester tester) async {
      await open(tester, SummaryRoutes.turns(sessionId), withCorners: false);
      expect(find.text('No turns to compare'), findsOneWidget);
    });
  });

  group('On the summary', () {
    Future<void> openSummary(
      WidgetTester tester, {
      double everyS = 0.1,
      bool withCorners = true,
      bool withSegments = true,
    }) => open(
      tester,
      SessionSummaryScreen.route(sessionId),
      everyS: everyS,
      withCorners: withCorners,
      withSegments: withSegments,
      size: const Size(402, 2400),
      summary: summaryJson(
        overrides: <String, Object?>{
          'best_lap_ms': driven.keys
              .map((int lap) => msTo(lap, 1))
              .reduce((int a, int b) => a < b ? a : b),
          'theoretical_best_ms': null,
        },
      ),
    );

    testWidgets('Time lost and Turns match the pages they open', (
      WidgetTester tester,
    ) async {
      final Finder seconds = find.textContaining(RegExp(r'^\d+\.\d\ds$'));
      await openSummary(tester);
      expect(find.byType(LossCurve), findsOneWidget);
      // The loss, then the only two turns that usually cost anything.
      final List<String> shown = <String>[
        for (final Text t in tester.widgetList<Text>(seconds)) t.data!,
      ];
      expect(shown, hasLength(3));
      expect(find.text('Turn 4'), findsOneWidget);

      await tester.tap(find.text('Time lost'));
      await tester.pumpAndSettle();
      expect(find.byType(TimeLostScreen), findsOneWidget);
      expect(tester.widget<Text>(seconds).data, shown[0]);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Turns'));
      await tester.pumpAndSettle();
      expect(find.byType(TurnsScreen), findsOneWidget);
      expect(find.text('+${shown[1]}'), findsOneWidget);
    });

    testWidgets('phone GPS says what turns need', (WidgetTester tester) async {
      await openSummary(tester, everyS: 1);
      expect(find.text('Time lost'), findsOneWidget);
      expect(find.text('Turns'), findsOneWidget);
      expect(find.textContaining('needs a GPS device'), findsOneWidget);
      expect(find.byType(TrackPartsMap), findsNothing);
    });

    testWidgets('cards with nothing to show are left out', (
      WidgetTester tester,
    ) async {
      await openSummary(tester, withCorners: false, withSegments: false);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Time lost'), findsNothing);
      expect(find.byType(TrackPartsMap), findsNothing);
    });
  });

  testWidgets('large text on a small phone overflows nothing', (
    WidgetTester tester,
  ) async {
    for (final Route<void> Function() route in <Route<void> Function()>[
      () => SummaryRoutes.timeLost(sessionId),
      () => SummaryRoutes.turns(sessionId),
    ]) {
      await open(
        tester,
        route(),
        size: const Size(320, 568),
        textScale: 2,
        theme: AppTheme.dark(),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
