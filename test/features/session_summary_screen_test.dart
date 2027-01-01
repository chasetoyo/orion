import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/driver_score_screen.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/lap_times_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/summary/driver_score_card.dart';
import 'package:orion/features/sessions/presentation/summary/summary_header.dart';
import 'package:orion/features/tracks/presentation/widgets/track_layout_mark.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_score_bar.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Widget host({
    ScriptedHttpService? http,
    Widget? home,
    List<StoredTrack> tracks = const <StoredTrack>[],
    List<Override> overrides = const <Override>[],
  }) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        trackStoreProvider.overrideWithValue(FakeTrackStore(tracks)),
        // sessionSummaryFetchProvider fires on every open where the store
        // doesn't already have a summary — a "still computing" response
        // keeps that a no-op rather than an error for every test that isn't
        // specifically about a scored session (which never issues the
        // request at all, since the store already has one).
        httpServiceProvider.overrideWithValue(
          http ??
              ScriptedHttpService(
                <Object?>[summaryComputingJson()],
                // The summary screen asks for the time-loss ranking as well as
                // its own summary. Registered by route rather than queued, so
                // no test depends on which provider resolves first.
                routes: <String, Object?>{
                  '/opportunities': emptyOpportunitiesJson(),
                },
              ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        roadMapTileSourceProvider.overrideWith(
          (Ref ref, Brightness brightness) => FakeMapTileSource(),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: home ?? SessionSummaryScreen(sessionId: sessionId),
      ),
    );
  }

  /// The page's list is lazy, so what is off screen isn't built.
  Future<void> scrollTo(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  /// Room for the cards under the tiles too.
  void useTallScreen(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> showTiles(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('Max G'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a scored session shows the overall and the four scores it is made of',
    (WidgetTester tester) async {
      useTallScreen(tester);
      await store.upsertSummary(sessionId, summary());

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      // Everything reads as whole numbers: the overall figure, then the four sub-scores in the order the design lists them.
      expect(find.text('76'), findsOneWidget);
      expect(find.text('64'), findsOneWidget); // Pace
      expect(find.text('79'), findsOneWidget); // Consistency
      expect(find.text('71'), findsOneWidget); // Control
      expect(find.text('82'), findsOneWidget); // Execution
      expect(find.text('Pace'), findsOneWidget);
      expect(find.text('Consistency'), findsOneWidget);
      expect(find.text('Control'), findsOneWidget);
      expect(find.text('Execution'), findsOneWidget);
      // The figures come straight after the best lap, ahead of the score.
      final List<double> down = <double>[
        for (final String text in <String>[
          '1:28.41',
          'Summary',
          'Total time',
          'Top speed',
          'Driver score',
        ])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(down, List<double>.of(down)..sort());
      // Carries no weight, so it lives on the driver score page.
      expect(find.text('Improvement'), findsNothing);
    },
  );

  testWidgets('a low-confidence score is dimmed and says so', (
    WidgetTester tester,
  ) async {
    useTallScreen(tester);
    Future<Color?> overallColor(double confidence) async {
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            overrides: <String, Object?>{'score_confidence': confidence},
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      return tester.widget<Text>(find.text('76')).style?.color;
    }

    // Five clean laps on a good recording, then four.
    final Color? confident = await overallColor(0.79);
    expect(find.text('Low confidence'), findsNothing);

    final Color? thin = await overallColor(0.69);
    expect(find.text('Low confidence'), findsOneWidget);
    expect(thin, isNot(confident));

    // The same goes for the page behind the card.
    await tester.ensureVisible(find.text('Pace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pace'));
    await tester.pumpAndSettle();
    expect(find.byType(DriverScoreScreen), findsOneWidget);
    expect(find.text('Low confidence'), findsOneWidget);
  });

  testWidgets('Max G is a dash, not the gravity figure, when unaligned', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson()
          ..remove('max_lat_g')
          ..remove('max_long_g'),
      ),
    );

    final ScriptedHttpService http = ScriptedHttpService(
      <Object?>[summaryComputingJson()],
      routes: <String, Object?>{'/opportunities': emptyOpportunitiesJson()},
    );
    await tester.pumpWidget(host(http: http));
    await tester.pumpAndSettle();

    await showTiles(tester);
    // A second request for this figure is what made the tile change on screen.
    expect(http.paths.where((String p) => p.endsWith('/gg')), isEmpty);
    expect(find.text('Max G'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('1.3g'), findsNothing);
  });

  testWidgets('a withheld overall renders the sub-scores plus the reason', (
    WidgetTester tester,
  ) async {
    useTallScreen(tester);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(lowConfidenceSummaryJson()),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Not an error state: a confidence floor withheld the headline, and the
    // four sub-scores underneath it are real.
    expect(find.text('Not enough data for an overall score'), findsOneWidget);
    // The headline gives its reason, but the four sub-scores are unaffected.
    expect(find.text('—'), findsNothing);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('82'), findsOneWidget);
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('a free drive gets its own card, not a scorecard with blanks', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(freeDriveSummaryJson()),
    );

    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          const <Object?>[],
          routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The header names the drive; "Unknown track" would read as a sync fault.
    expect(find.text('Free drive'), findsOneWidget);
    expect(find.text('Unknown track'), findsNothing);
    // The route, drawn from the trace, stands in for a layout outline.
    // On the roads, with no line across the eight minutes without GPS.
    final RoadMap map = tester.widget<RoadMap>(find.byType(RoadMap));
    expect(map.route, hasLength(4));
    expect(map.breaks, <int>{3});
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    // No scorecard: a free drive is never scored.
    expect(find.text('Overall'), findsNothing);
    final List<double> down = <double>[
      for (final String text in <String>[
        'Summary',
        'Distance',
        'Avg speed',
        'Speed, mph',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(down, List<double>.of(down)..sort());
    expect(find.byType(DriverScoreCard), findsNothing);
    // The server's first-to-last-sample duration, not end minus start.
    expect(find.text('29 min', findRichText: true), findsOneWidget);
    // No score row: a drive with no laps is not graded.
    expect(find.text('Control'), findsNothing);
    expect(find.text('68'), findsNothing);
    // The map is the way in to the replay, and says so.
    expect(find.text('Replay drive'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Replay drive')), findsOneWidget);
    expect(find.text('Not applicable to a free drive'), findsNothing);
    expect(find.textContaining('no driver score'), findsNothing);
  });

  testWidgets('a drive over an hour is timed in hours and minutes', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(<String, Object?>{
        ...freeDriveSummaryJson(),
        'duration_ms': const Duration(hours: 1, minutes: 5).inMilliseconds,
      }),
    );
    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          const <Object?>[],
          routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 hr 5 min', findRichText: true), findsOneWidget);
  });

  testWidgets('tapping the route opens the replay of the drive', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(freeDriveSummaryJson()),
    );
    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          const <Object?>[],
          routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RoadMap));
    await tester.pumpAndSettle();

    expect(find.byType(DriveReplayScreen), findsOneWidget);
  });

  testWidgets('tapping the outline replays the best lap', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());
    await store.seedLaps(sessionId, <ApiLap>[
      for (final (int lap, int ms) in <(int, int)>[
        (1, 90100),
        (2, 88412),
        (3, 89500),
      ])
        ApiLap.fromJson(
          lapJson(
            lapNumber: lap,
            id: 'lap-$lap',
            durationMs: ms,
            quality: 'clean',
          ),
        ),
    ]);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TrackLayoutMark).first);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<LapPlaybackScreen>(find.byType(LapPlaybackScreen))
          .lapNumber,
      2,
    );
  });

  testWidgets('an unscored session shows the scoring-in-progress state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
    expect(find.byType(RlScoreBar), findsNothing);
  });

  testWidgets('a session the server gave up on stops saying to check back', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        summaryStatus: SummaryStatus.failed,
        summaryAttempts: SummaryStatus.maxAttempts,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.text('Scoring didn\'t finish'), findsOneWidget);
  });

  testWidgets('a session the server gave up on can be scored again', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        summaryStatus: SummaryStatus.failed,
        summaryAttempts: SummaryStatus.maxAttempts,
      ),
    ]);
    Object? answer = const NetworkFailure();
    final Map<String, Object?> routes = <String, Object?>{
      '/summary': summaryComputingJson(),
      '/summary/retry': answer,
    };
    final ScriptedHttpService http = ScriptedHttpService(
      // For whatever the sync asks.
      List<Object?>.filled(10, const NetworkFailure(), growable: true),
      routes: routes,
    );
    await tester.pumpWidget(host(http: http));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No connection'), findsOneWidget);

    answer = <String, Object?>{'summary_status': 'pending'};
    routes['/summary/retry'] = answer;
    final int asked = http.paths.length;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('No connection'), findsNothing);
    expect(http.paths.skip(asked), contains(endsWith('/summary/retry')));
    expect(
      http.paths.skip(asked + 1),
      isNotEmpty,
      reason: 'a sync, which is how the phone hears it is being scored',
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a failure with attempts left is still worth waiting for', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        summaryStatus: SummaryStatus.failed,
        summaryAttempts: 1,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
  });

  testWidgets('an untimed session says nothing about scoring', (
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

    // Nothing scores a free drive, so the page neither implies a delay nor
    // explains the absence.
    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.byType(RlEmptyState), findsNothing);
  });

  testWidgets('a long track name wraps instead of shrinking or clipping', (
    WidgetTester tester,
  ) async {
    const String name = 'Thunderhill Raceway Park East Bypass Clockwise';
    store = FakeSessionStore(<StoredSession>[
      storedSession(id: sessionId, trackName: name),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final Finder title = find.text(name);
    final Text text = tester.widget(title);
    expect(text.maxLines, isNull);
    expect(
      find.ancestor(of: title, matching: find.byType(FittedBox)),
      findsNothing,
    );
    // Taller than one line of the title style, so it really did wrap; and the
    // menu stays level with the first line rather than the middle.
    final double lineHeight = text.style!.fontSize! * text.style!.height!;
    expect(tester.getSize(title).height, greaterThan(lineHeight * 1.5));
    expect(
      tester.getTopLeft(find.bySemanticsLabel('More options')).dy,
      lessThanOrEqualTo(tester.getTopLeft(title).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('back and the menu stay put and work once scrolled', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final Finder back = find.bySemanticsLabel('Back');
    final Finder more = find.bySemanticsLabel('More options');
    final Offset backAt = tester.getCenter(back);
    final Offset moreAt = tester.getCenter(more);
    final double tileAt = tester.getTopLeft(find.text('Total time')).dy;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Total time')).dy, lessThan(tileAt));
    expect(tester.getCenter(back), backAt);
    expect(tester.getCenter(more), moreAt);

    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('a zero-time last lap is neither best nor a reference', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'l1', durationMs: 122300, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'l2', durationMs: 121800, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 3, id: 'l3', durationMs: 142800, quality: 'in'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 4, id: 'l4', durationMs: 0, quality: 'in'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('2:01.80')).palette;
    expect(
      tester.widget<Text>(find.text('2:01.80')).style?.color,
      palette.success,
    );
    expect(find.text('2:22.80'), findsNothing);
    expect(find.text('0.00'), findsNothing);
  });

  testWidgets(
    'the optimal lap reads the same on the summary and the lap times',
    (WidgetTester tester) async {
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            overrides: <String, Object?>{
              'best_lap_ms': 88412,
              'theoretical_best_ms': 87100,
            },
          ),
        ),
      );
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(
          lapJson(
            lapNumber: 1,
            id: 'lap-1',
            durationMs: 88412,
            quality: 'clean',
          ),
        ),
        ApiLap.fromJson(
          lapJson(
            lapNumber: 2,
            id: 'lap-2',
            durationMs: 90000,
            quality: 'clean',
          ),
        ),
        // An unclosed in-lap must never feed the figure.
        ApiLap.fromJson(lapJson(lapNumber: 3, id: 'lap-3', quality: 'in')),
      ]);

      await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
      await tester.pumpAndSettle();
      expect(find.text('Optimal lap'), findsOneWidget);
      expect(find.text('1:27.10'), findsOneWidget);

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await scrollTo(tester, '1.31s');
      // 1:28.412 against that same 1:27.100.
      expect(find.text('1.31s'), findsOneWidget);
    },
  );

  testWidgets('tapping a closed lap pushes lap playback', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lap 1'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsOneWidget);
  });

  testWidgets('a non-clean lap is set apart and explains itself on tap', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(
          lapNumber: 2,
          id: 'lap-2',
          durationMs: 99000,
          quality: 'traffic',
          qualityReason: 'segment 3 was 4.1s slower than the median',
        ),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Lap 2 · Traffic'), findsOneWidget);

    await tester.tap(find.text('Lap 2 · Traffic'));
    await tester.pumpAndSettle();

    expect(
      find.text('Slowed by something other than your driving.'),
      findsOneWidget,
    );
  });

  testWidgets('an unjudged lap does not read as clean', (
    WidgetTester tester,
  ) async {
    // A session recorded before the classifier existed: Perseus omits the
    // column entirely, and "not yet judged" must not launder into "good".
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Lap 1 · Unjudged'), findsOneWidget);

    await tester.tap(find.text('Lap 1 · Unjudged'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining('Not judged yet'), findsOneWidget);
  });

  Future<void> seedLapTimes(List<int> times) =>
      store.seedLaps(sessionId, <ApiLap>[
        for (final (int i, int ms) in times.indexed)
          ApiLap.fromJson(
            lapJson(
              lapNumber: i + 1,
              id: 'lap-${i + 1}',
              durationMs: ms,
              quality: 'clean',
            ),
          ),
      ]);

  testWidgets('the best lap leads, with its gap to the previous best', (
    WidgetTester tester,
  ) async {
    await seedLapTimes(<int>[90000, 88412]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Best lap · Lap 2'), findsOneWidget);
    expect(find.text('1:28.41'), findsOneWidget);
    expect(find.text('+2.11'), findsOneWidget);
    expect(find.text('vs previous best'), findsOneWidget);
    expect(find.text('First time here'), findsNothing);
  });

  group('without a previous best', () {
    Future<void> open(
      WidgetTester tester, {
      List<StoredSession> earlier = const <StoredSession>[],
      Map<String, Object?> overrides = const <String, Object?>{},
    }) async {
      store = FakeSessionStore(<StoredSession>[
        storedSession(
          id: sessionId,
          trackConfigId: 'layout',
          startedAt: DateTime.utc(2026, 7, 20),
        ),
        ...earlier,
      ]);
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            scoreReasons: <String, String>{'score_pace': 'no_reference'},
            overrides: <String, Object?>{
              'score_pace': null,
              'pace_reference_ms': null,
              'pace_reference_source': null,
              ...overrides,
            },
          ),
        ),
      );
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
    }

    testWidgets('a first visit says so', (WidgetTester tester) async {
      useTallScreen(tester);
      await open(tester);
      expect(find.text('First time here'), findsOneWidget);
      expect(find.text('Now your time to beat'), findsOneWidget);
      expect(find.text('vs previous best'), findsNothing);
      // Pace has nothing to be scored against.
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('a return after a visit with no good lap does not', (
      WidgetTester tester,
    ) async {
      await open(
        tester,
        earlier: <StoredSession>[
          storedSession(
            id: 'earlier',
            trackConfigId: 'layout',
            startedAt: DateTime.utc(2026, 5),
          ),
        ],
      );
      expect(find.text('First time here'), findsNothing);
      expect(find.text('Now your time to beat'), findsOneWidget);
    });

    testWidgets("another car's scaled time is not a previous best", (
      WidgetTester tester,
    ) async {
      await open(
        tester,
        overrides: <String, Object?>{
          'pace_reference_ms': 86300,
          'pace_reference_source': 'personal_best_scaled',
        },
      );
      expect(find.text('First time in this car'), findsOneWidget);
      expect(find.text('vs previous best'), findsNothing);
    });
  });

  testWidgets('a layout with no sectors hides Time lost and Execution', (
    WidgetTester tester,
  ) async {
    useTallScreen(tester);
    await seedLapTimes(<int>[90000, 88412]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(
          scoreReasons: <String, String>{'score_execution': 'no_segments'},
          overrides: <String, Object?>{
            'score_execution': null,
            'theoretical_best_ms': null,
          },
        ),
      ),
    );
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Time lost'), findsNothing);
    expect(find.text('Execution'), findsNothing);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Laps'), findsOneWidget);
    await showTiles(tester);
    expect(find.text('Summary'), findsOneWidget);
  });

  testWidgets('time lost is the best lap against the best sectors', (
    WidgetTester tester,
  ) async {
    await seedLapTimes(<int>[90000, 88412]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await scrollTo(tester, '1.47s');
    expect(find.text('Lap 2 vs best sectors'), findsOneWidget);
    expect(find.text('1.47s'), findsOneWidget);
  });

  testWidgets('the laps card opens the lap times', (WidgetTester tester) async {
    await seedLapTimes(<int>[90000, 88412]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await scrollTo(tester, 'Laps');
    await tester.tap(find.text('Laps'));
    await tester.pumpAndSettle();
    expect(find.byType(LapTimesScreen), findsOneWidget);
  });

  testWidgets('the header keeps the date and layout when scrolled', (
    WidgetTester tester,
  ) async {
    await seedLapTimes(<int>[90000, 88412]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    List<String> lines() => <String>[
      for (final Text text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(SummaryHeader),
          matching: find.byType(Text),
        ),
      ))
        text.data!,
    ];
    final List<String> before = lines();
    expect(before, hasLength(2));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(lines(), before);
  });

  testWidgets('large type on a small phone fits', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await seedLapTimes(<int>[90000, 88412, 131000]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await showTiles(tester);
    expect(tester.takeException(), isNull);
  });
}
