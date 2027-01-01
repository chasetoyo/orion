import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_choices_controller.dart';
import 'package:orion/features/sessions/application/playback_view_controller.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/ghost_lap_painter.dart';
import 'package:orion/features/sessions/presentation/widgets/lane_guide.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_line_painter.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_shape_view.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_channel_sheet.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_controls.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_drive_view.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_lanes.dart';
import 'package:orion/features/sessions/presentation/widgets/race_dash.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/services/maps/map_tile_source.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_scroll_cue.dart';
import 'package:orion/widgets/rl_scrubber.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/playback_opened_on.dart';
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
    InMemoryKeyValueStore? prefs,
    MapTileSource? tiles,
    int lapNumber = 1,
    PlaybackTab tab = PlaybackTab.line,
    List<String>? graphs,
    String? mapChannel,
  }) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        httpServiceProvider.overrideWithValue(
          http ?? ScriptedHttpService(<Object?>[]),
        ),
        keyValueStoreProvider.overrideWithValue(
          prefs ?? InMemoryKeyValueStore(),
        ),
        playbackOpenedOn(tab: tab, graphs: graphs, mapChannel: mapChannel),
        if (tiles != null) replayTileSourceProvider.overrideWithValue(tiles),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: LapPlaybackScreen(sessionId: sessionId, lapNumber: lapNumber),
      ),
    );
  }

  bool following(WidgetTester tester) => tester
      .widget<PlaybackFollowToggle>(find.byType(PlaybackFollowToggle))
      .following;

  Future<void> showGraphs(WidgetTester tester) async {
    await tester.tap(find.text('Graphs'));
    await tester.pump();
  }

  Future<void> chooseLap(WidgetTester tester, String from, String to) async {
    await tester.tap(
      find.bySemanticsLabel(RegExp('$from.*Choose another lap')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(RlSheet), matching: find.text(to)),
    );
  }

  Future<void> seedTwoSampleLap() async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
    ]);
    await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
      ),
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 2, lat: 39.24, lng: -77.96, lapNumber: 1),
      ),
    ]);
  }

  /// Opens the Display sheet, picks [graphs] and closes it again.
  Future<void> pickGraphs(WidgetTester tester, String graphs) async {
    await tester.tap(find.bySemanticsLabel('Display'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(graphs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  }

  /// Opens the Display sheet on the driver's own graphs.
  Future<void> openCustom(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Display'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
  }

  testWidgets('the gap reads off the server delta as the lap plays', (
    WidgetTester tester,
  ) async {
    await seedTwoSampleLap();
    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{
            '/delta': deltaJson(),
            '/laps': <Object?>[],
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // halfway
    expect(find.bySemanticsLabel(RegExp('Gap')), findsOneWidget);
    // Mid-lap it reads off the grid: index 2 of 4, 31 ms ahead.
    expect(find.textContaining('0.03'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2)); // past the end
    // At the line it is the lap times' difference (88.412 s against
    // 88.940 s): ahead, though the grid's last point says +44 ms behind.
    expect(find.text('−0.53'), findsOneWidget);
    expect(find.textContaining('0.04'), findsNothing);
  });

  testWidgets('the lap list offers a lap the classifier rejected', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'l1', durationMs: 2000, quality: 'invalid'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'l2', durationMs: 2000, quality: 'clean'),
      ),
    ]);
    await tester.pumpWidget(host(lapNumber: 2));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Lap 2'));
    await tester.pumpAndSettle();
    expect(find.text('Lap 1'), findsOneWidget);
  });

  testWidgets('no comparison shows no gap at all', (WidgetTester tester) async {
    await seedTwoSampleLap();
    await tester.pumpWidget(host());
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Gap')), findsNothing);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('plays a cached lap: line, scrubber and a live speed readout', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
    ]);
    await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
      ApiTelemetrySample.fromJson(
        sampleJson(
          elapsedS: 0,
          lat: 39.23,
          lng: -77.97,
          lapNumber: 1,
          speedMph: 40,
        ),
      ),
      ApiTelemetrySample.fromJson(
        sampleJson(
          elapsedS: 2,
          lat: 39.24,
          lng: -77.96,
          lapNumber: 1,
          speedMph: 80,
        ),
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pump(); // let the cached-data futures resolve
    await tester.pump(); // rebuild now that a controller exists

    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.byType(RlScrubber), findsOneWidget);
    // Auto-plays on entry.
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    await showGraphs(tester);
    expect(find.text('40 mph'), findsWidgets);

    await tester.pump(const Duration(seconds: 1)); // halfway through the lap
    expect(find.text('60 mph'), findsWidgets);

    await tester.pump(const Duration(seconds: 2)); // past the end
    expect(find.text('80 mph'), findsWidgets);
    // Stops cleanly at the end rather than looping.
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });

  testWidgets('a saved map channel this lap lacks falls back to pace colours', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
    ]);
    await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
      ),
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 2, lat: 39.24, lng: -77.96, lapNumber: 1),
      ),
    ]);

    await tester.pumpWidget(host(mapChannel: 'Engine RPM'));
    await tester.pump();
    await tester.pump();

    final LapLinePainter painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint c) => c.foregroundPainter)
        .whereType<LapLinePainter>()
        .single;
    expect(painter.pointColors, isNull);
  });

  group('the lap trace', () {
    LapLinePainter painter(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint c) => c.foregroundPainter)
        .whereType<LapLinePainter>()
        .single;

    double span(WidgetTester tester) =>
        (painter(tester).points.last - painter(tester).points.first).distance;

    /// Paused halfway round, where the car is midway between the samples.
    Future<void> pauseHalfway(WidgetTester tester) async {
      await seedTwoSampleLap();
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setBool(PlaybackViewController.onMapKey, value: false);
      await prefs.setBool(PlaybackViewController.followingKey, value: false);
      await tester.pumpWidget(host(prefs: prefs));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
    }

    Offset car(WidgetTester tester) => Offset.lerp(
      painter(tester).points.first,
      painter(tester).points.last,
      painter(tester).liveElapsedS / 2,
    )!;

    testWidgets('pinches larger without the map tiles', (
      WidgetTester tester,
    ) async {
      await pauseHalfway(tester);
      expect(find.byType(Image), findsNothing);
      final double before = span(tester);

      final Offset centre = tester.getCenter(find.byType(RlMap));
      final TestGesture a = await tester.startGesture(
        centre - const Offset(20, 0),
      );
      final TestGesture b = await tester.startGesture(
        centre + const Offset(20, 0),
      );
      await a.moveBy(const Offset(-60, 0));
      await b.moveBy(const Offset(60, 0));
      await a.up();
      await b.up();
      await tester.pumpAndSettle();

      expect(span(tester), greaterThan(before * 1.5));
    });

    testWidgets('following zooms in on the car and stays on it', (
      WidgetTester tester,
    ) async {
      await pauseHalfway(tester);
      final double before = span(tester);
      final Offset centre = tester
          .getSize(find.byType(RlMap))
          .center(Offset.zero);

      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      expect(span(tester), greaterThan(before * 2));
      // It looks a little ahead of the car, not at it.
      expect((car(tester) - centre).distance, lessThan(60));

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter(tester).liveElapsedS, greaterThan(1.2));
      // It looks a little ahead of the car, not at it.
      expect((car(tester) - centre).distance, lessThan(60));

      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      expect(span(tester), closeTo(before, 0.5));
    });

    testWidgets('a drag lets go of the car and leaves the zoom', (
      WidgetTester tester,
    ) async {
      await pauseHalfway(tester);
      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      final double zoomed = span(tester);

      await tester.drag(find.byType(RlMap), const Offset(0, 100));
      await tester.pumpAndSettle();

      expect(following(tester), isFalse);
      expect(span(tester), closeTo(zoomed, 0.5));
    });
  });

  testWidgets('opens on the map following the car, and remembers a change', (
    WidgetTester tester,
  ) async {
    bool onMap() => tester.widget<RlMap>(find.byType(RlMap)).showTiles;
    Future<void> open(InMemoryKeyValueStore prefs) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host(prefs: prefs));
      await tester.pump();
      await tester.pump();
    }

    await seedTwoSampleLap();
    final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
    await open(prefs);
    expect(onMap(), isTrue);
    expect(following(tester), isTrue);

    // Dragging looks around this once; it is not a saved choice.
    await tester.drag(find.byType(RlMap), const Offset(0, 100));
    await tester.pump();
    expect(following(tester), isFalse);
    await open(prefs);
    expect(following(tester), isTrue);

    await tester.tap(find.byType(PlaybackFollowToggle));
    await tester.pump();
    await tester.tap(find.byType(PlaybackMapToggle));
    await tester.pumpAndSettle();
    await open(prefs);
    expect(onMap(), isFalse);
    expect(following(tester), isFalse);
  });

  testWidgets('satellite imagery shows every credit, and the map only one', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 667));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await seedTwoSampleLap();
    await tester.pumpWidget(host(tiles: FakeMapTileSource(isImagery: true)));
    await tester.pumpAndSettle();
    for (final String credit in <String>[
      '© Mapbox',
      '© OpenStreetMap',
      '© Maxar',
      'Improve this map',
    ]) {
      expect(find.text(credit), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Mapbox'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host(tiles: FakeMapTileSource()));
    await tester.pumpAndSettle();
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('© Mapbox'), findsNothing);
  });

  group('a compared lap', () {
    const String older = 'older-session';

    /// The replayed lap covers the road in 20 s; both others take 10 s.
    Future<void> seedGhosts() async {
      store = FakeSessionStore(<StoredSession>[
        storedSession(id: sessionId, trackConfigId: 'club'),
        storedSession(
          id: older,
          trackConfigId: 'club',
          startedAt: DateTime(2026, 9, 12, 14),
        ),
        storedSession(
          id: 'elsewhere',
          trackConfigId: 'other',
          startedAt: DateTime(2026, 8),
        ),
      ]);
      for (final (String id, int lap, int seconds) in <(String, int, int)>[
        (sessionId, 1, 20),
        (sessionId, 2, 10),
        (older, 4, 10),
      ]) {
        final List<ApiTelemetrySample> samples = <ApiTelemetrySample>[
          for (final int i in <int>[0, 1])
            ApiTelemetrySample.fromJson(
              sampleJson(
                elapsedS: i * seconds.toDouble(),
                lat: 39.23 + i * 0.01,
                lng: -77.97 + i * 0.01,
                lapNumber: lap,
              ),
            ),
        ];
        await store.seedSamples(id, lap, samples);
      }
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'l1', durationMs: 20000)),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'l2', durationMs: 10000)),
      ]);
      await store.seedLaps(older, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 4, id: 'l4', durationMs: 10000)),
      ]);
    }

    Future<void> openSheet(
      WidgetTester tester, {
      PlaybackTab tab = PlaybackTab.line,
    }) async {
      await tester.pumpWidget(host(tab: tab));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.compare_arrows_rounded));
      await tester.pumpAndSettle();
    }

    Finder lapRow(String lap) =>
        find.descendant(of: find.byType(RlSheet), matching: find.text(lap));

    Finder ghost() => find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is GhostLapPainter,
    );

    testWidgets('from this session drives ahead, with the gap to it', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await openSheet(tester);
      // The lap on screen is not its own ghost.
      expect(lapRow('Lap 1'), findsNothing);
      await tester.tap(lapRow('Lap 2'));
      await tester.pumpAndSettle();

      expect(find.text('Lap 2'), findsWidgets);
      // A quarter round at 5 s, where the ghost was at 2.5 s.
      expect(find.text('+2.50'), findsOneWidget);
      final CustomPaint paint = tester.widget<CustomPaint>(ghost());
      final GhostLapPainter painter = paint.painter! as GhostLapPainter;
      final Offset half = Offset.lerp(
        painter.points.first,
        painter.points.last,
        0.5,
      )!;
      expect((painter.car - half).distance, lessThan(1));

      await tester.tap(find.bySemanticsLabel(RegExp('Compared with Lap 2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop comparing'));
      await tester.pumpAndSettle();
      expect(ghost(), findsNothing);
    });

    testWidgets('on the Drive tab is up the road, its speed on the dial', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedGhosts();
      await openSheet(tester, tab: PlaybackTab.drive);
      await tester.tap(lapRow('Lap 2'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('2.50 s behind'), findsOne);
      final PlaybackDriveView view = tester.widget<PlaybackDriveView>(
        find.byType(PlaybackDriveView),
      );
      // Five seconds in: a quarter of the way round, and half.
      expect(
        view.lap.metresAt(view.seconds) / view.lap.line.lengthM,
        closeTo(0.25, 0.01),
      );
      expect(
        view.rival!.lap.metresAt(view.rival!.seconds) /
            view.rival!.lap.line.lengthM,
        closeTo(0.5, 0.01),
      );
      // The other lap's speed is on the dash, and again under its preset.
      final RaceDash dash = tester.widget<RaceDash>(find.byType(RaceDash));
      final String other = dash.speed.other!;
      expect(
        find.descendant(
          of: find.byKey(RaceDash.speedKey),
          matching: find.text(other),
        ),
        // The two laps can be at one speed.
        findsNWidgets(dash.speed.value == other ? 2 : 1),
      );
      expect(dash.load?.other, view.rival!.lap.loadAt(view.rival!.seconds));
      expect(find.text('vs $other'), findsOneWidget);
    });

    testWidgets('colours the graphs by the time lost and gained', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await openSheet(tester);
      await tester.tap(lapRow('Lap 2'));
      await tester.pumpAndSettle();
      await showGraphs(tester);

      expect(find.text('Lost'), findsOneWidget);
      expect(find.text('Gained'), findsOneWidget);
      // Lap 1 takes twice as long, so it is losing time all the way round.
      expect(
        tester
            .widget<LapShapeView>(find.byType(LapShapeView))
            .inks
            .map((LapInk ink) => ink.color),
        everyElement(tester.element(find.byType(LapShapeView)).palette.danger),
      );
    });

    testWidgets('the gap is a graph like any other, off until picked', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await openSheet(tester);
      await tester.tap(lapRow('Lap 2'));
      await tester.pumpAndSettle();
      await showGraphs(tester);
      List<String> graphs() => <String>[
        for (final PlaybackChannel c
            in tester
                .widget<PlaybackLanes>(find.byType(PlaybackLanes))
                .channels)
          c.id,
      ];
      expect(find.text('Gap'), findsNothing);

      Future<void> toggle(String name) async {
        final Finder row = find.descendant(
          of: find.byType(PlaybackDisplaySheet),
          matching: find.text(name),
        );
        await tester.ensureVisible(row);
        await tester.tap(row);
        await tester.pumpAndSettle();
      }

      await openCustom(tester);
      await toggle('Speed');
      await toggle('Gap');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Gap'), findsOneWidget);
      expect(graphs().last, PlaybackChannel.gapId);

      // A preset takes it down again.
      await pickGraphs(tester, 'Handling');
      expect(find.text('Gap'), findsNothing);
      expect(graphs(), isNot(contains(PlaybackChannel.gapId)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays while the lap is switched', (WidgetTester tester) async {
      await seedGhosts();
      await openSheet(tester);
      await tester.tap(find.text('12 Sep 2026'));
      await tester.pumpAndSettle();
      await tester.tap(lapRow('Lap 4'));
      await tester.pumpAndSettle();

      await chooseLap(tester, 'Lap 1', 'Lap 2');
      await tester.pump();
      // No blank frame between the two laps.
      expect(find.byType(RlMap), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('Lap 2'), findsWidgets);
      expect(find.text('Lap 4'), findsOneWidget);
      expect(find.text('12 Sep, 10.00'), findsOneWidget);
      expect(ghost(), findsOneWidget);
      // Back at the start line and waiting, though lap 1 was 5 s in.
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(tester.widget<RlScrubber>(find.byType(RlScrubber)).progress, 0);
      expect(find.text('+0.00'), findsOneWidget);
    });

    testWidgets('switching laps glides to the start', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      LapLinePainter line() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((CustomPaint p) => p.foregroundPainter)
          .whereType<LapLinePainter>()
          .single;
      // Playing, lap 2 would run on from its start.
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lap 1'));
      await tester.pumpAndSettle();
      final Offset before = line().points.first;
      await tester.tap(
        find.descendant(of: find.byType(RlSheet), matching: find.text('Lap 2')),
      );
      await tester.pump();
      // The camera has not cut away from where it was.
      expect((line().points.first - before).distance, lessThan(1));

      await tester.pumpAndSettle();
      final Offset centre = tester
          .getSize(find.byType(RlMap))
          .center(Offset.zero);
      expect((line().points.first - centre).distance, lessThan(60));
    });

    testWidgets('is dropped when it becomes the lap playing', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await openSheet(tester);
      await tester.tap(lapRow('Lap 2'));
      await tester.pumpAndSettle();
      await chooseLap(tester, 'Lap 1', 'Lap 2');
      await tester.pumpAndSettle();
      expect(ghost(), findsNothing);
      expect(find.bySemanticsLabel('Compare'), findsOneWidget);
    });

    testWidgets('that is slower still finishes, while the car waits', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await tester.pumpWidget(host(lapNumber: 2));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.compare_arrows_rounded));
      await tester.pumpAndSettle();
      await tester.tap(lapRow('Lap 1'));
      await tester.pumpAndSettle();
      // A longer replay, at the same moment of it.
      expect(find.text('5.00'), findsOneWidget);

      double ghostShare() {
        final GhostLapPainter painter =
            tester.widget<CustomPaint>(ghost()).painter! as GhostLapPainter;
        return (painter.car - painter.points.first).distance /
            (painter.points.last - painter.points.first).distance;
      }

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      // 15 s in: home in 10, the 20 s ghost three quarters round.
      expect(find.text('10.00'), findsWidgets);
      expect(find.text('−10.00'), findsOneWidget);
      expect(ghostShare(), closeTo(0.75, 0.02));

      await tester.pump(const Duration(seconds: 6));
      expect(ghostShare(), closeTo(1, 0.001));
      expect(find.text('10.00'), findsWidgets);
    });

    testWidgets('can come from another session at the same layout', (
      WidgetTester tester,
    ) async {
      await seedGhosts();
      await openSheet(tester);
      expect(find.text('1 Aug 2026'), findsNothing);
      await tester.ensureVisible(find.text('12 Sep 2026'));
      await tester.tap(find.text('12 Sep 2026'));
      await tester.pumpAndSettle();
      await tester.tap(lapRow('Lap 4'));
      await tester.pumpAndSettle();

      expect(ghost(), findsOneWidget);
      expect(find.text('Lap 4'), findsOneWidget);
      expect(find.text('12 Sep, 10.00'), findsOneWidget);
    });

    testWidgets('that has no telemetry says so', (WidgetTester tester) async {
      await seedGhosts();
      await store.seedLaps(older, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 9, id: 'l9', durationMs: 10000)),
      ]);
      await openSheet(tester);
      await tester.ensureVisible(find.text('12 Sep 2026'));
      await tester.tap(find.text('12 Sep 2026'));
      await tester.pumpAndSettle();
      await tester.tap(lapRow('Lap 9'));
      await tester.pumpAndSettle();

      expect(ghost(), findsNothing);
      expect(find.text("Couldn't load that lap."), findsOneWidget);
    });
  });

  group('turns', () {
    /// A straight road, slowing for two turns: 200 m in and 600 m in.
    Future<void> seedTurns(
      WidgetTester tester, {
      PlaybackTab tab = PlaybackTab.line,
    }) async {
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'l1', durationMs: 40000)),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'l2', durationMs: 40000)),
      ]);
      for (final int lap in <int>[1, 2]) {
        await store.seedSamples(sessionId, lap, <ApiTelemetrySample>[
          for (int i = 0; i <= 80; i++)
            ApiTelemetrySample.fromJson(
              sampleJson(
                elapsedS: i / 2,
                lat: 39.23 + i * 10 / 111195,
                lng: -77.97,
                lapNumber: lap,
                speedMph: switch (i) {
                  20 => 41.0 + lap,
                  60 => 51.0 + lap,
                  _ => 90,
                },
                accelX: i.isEven ? -0.5 : 0.4,
              ),
            ),
        ]);
      }
      Map<String, Object?> corner(int lap, int index, double at, double mph) =>
          <String, Object?>{
            'id': '$lap-$index',
            'lap_id': 'l$lap',
            'session_id': sessionId,
            'lap_number': lap,
            'corner_index': index,
            'apex_distance_m': at,
            'min_speed_mph': mph,
            'entry_speed_mph': 101.0 + lap,
            'exit_speed_mph': 71.0 + lap,
            if (index == 0) 'brake_point_m': 80.0 + lap * 10,
          };
      await tester.pumpWidget(
        host(
          tab: tab,
          http: ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              '/corners': <String, Object?>{
                'session_id': sessionId,
                'corner_count': 2,
                'corners': <Object?>[
                  for (final int lap in <int>[1, 2]) ...<Object?>[
                    corner(lap, 0, 206, 41.0 + lap),
                    corner(lap, 1, 594, 51.0 + lap),
                  ],
                ],
              },
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
    }

    testWidgets('the Drive tab reads out the graphs that are up', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester, tab: PlaybackTab.drive);
      expect(find.text('Turn 1'), findsOneWidget);
      expect(find.text('Speed'), findsOneWidget);
      expect(find.text('Lat G'), findsOneWidget);
      expect(find.text('Long G'), findsOneWidget);
      expect(find.byType(GMeter), findsOneWidget);
      await pickGraphs(tester, 'Elevation');
      expect(find.text('Altitude'), findsOneWidget);
      expect(find.text('Lat G'), findsNothing);
    });

    testWidgets('the panel follows the car, and its arrows move it', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester);
      expect(find.text('Turn 1'), findsOneWidget);
      expect(find.text('102'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      // 90 m, in feet.
      expect(find.text('295'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Next turn'));
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.text('None'), findsOneWidget);
      // 45 m before it, at 20 m/s.
      expect(
        tester.widget<RlScrubber>(find.byType(RlScrubber)).progress,
        closeTo(555 / 800, 0.01),
      );
      // Paused stays paused, and the last turn leads back to the first.
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Next turn'));
      await tester.pumpAndSettle();
      expect(find.text('Turn 1'), findsOneWidget);
    });

    testWidgets('two laps are given side by side, with one unit', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester);
      final int units = find.text('mph').evaluate().length;
      await tester.tap(find.byIcon(Icons.compare_arrows_rounded));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(RlSheet), matching: find.text('Lap 2')),
      );
      await tester.pumpAndSettle();
      expect(find.text('42'), findsOneWidget);
      expect(find.text('43'), findsOneWidget);
      expect(find.text('mph'), findsNWidgets(units));
      expect(tester.takeException(), isNull);
    });

    PlaybackLanes lanes(WidgetTester tester) =>
        tester.widget<PlaybackLanes>(find.byType(PlaybackLanes));
    double zoomed(WidgetTester tester) =>
        tester.widget<LapShapeView>(find.byType(LapShapeView)).zoom;

    Future<void> tapSecondTurn(WidgetTester tester) async {
      // It is three quarters of the way round.
      final Rect strip = tester.getRect(find.byType(LaneTurnStrip));
      await tester.tapAt(
        Offset(
          strip.left +
              LaneGuide.left +
              (strip.width - LaneGuide.left - LaneGuide.right) * 0.74,
          strip.center.dy,
        ),
      );
    }

    testWidgets('a turn zooms the same graphs in on it, and back out', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester, tab: PlaybackTab.graphs);
      double progress() =>
          tester.widget<RlScrubber>(find.byType(RlScrubber)).progress;
      expect(find.text('Turn 1'), findsOneWidget);
      expect(zoomed(tester), 0);
      expect(lanes(tester).windowS, 40);
      final List<PlaybackChannel> graphs = lanes(tester).channels;
      expect(graphs, hasLength(greaterThan(1)));

      final double from = progress();
      await tapSecondTurn(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 225));
      // On its way there rather than cut to it.
      expect(progress(), inExclusiveRange(from, 555 / 800));
      expect(zoomed(tester), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);
      expect(progress(), closeTo(555 / 800, 0.01));
      expect(zoomed(tester), 1);
      expect(lanes(tester).windowS, 8);
      expect(lanes(tester).channels, graphs);
      // It was paused, and still is.
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      // The graphs run on past the turn's end, under the finger.
      await tester.dragFrom(
        tester.getBottomLeft(find.text('Speed')) + const Offset(100, 20),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(progress(), lessThan(0.65));

      final double before = progress();
      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      expect(zoomed(tester), 0);
      expect(lanes(tester).windowS, 40);
      expect(progress(), before);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a replay runs on from the turn it glides to', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester, tab: PlaybackTab.graphs);
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tapSecondTurn(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      double progress() =>
          tester.widget<RlScrubber>(find.byType(RlScrubber)).progress;
      final double there = progress();
      await tester.pump(const Duration(seconds: 1));
      expect(progress(), closeTo(there + 1 / 40, 0.005));

      // Paused mid-glide, it arrives and stops.
      await tester.tap(find.byType(LaneTurnStrip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });

    testWidgets('a turn on the graphs map opens it, on a small phone too', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedTurns(tester, tab: PlaybackTab.graphs);
      final LapShapeView map = tester.widget<LapShapeView>(
        find.byType(LapShapeView),
      );
      final Rect panel = tester.getRect(find.byType(LapShapeView));
      final LapFit fit = LapFit.of(
        map.shape.posts,
        size: panel.size,
        mayTurn: true,
      );
      await tester.tapAt(
        panel.topLeft + fit.toScreen(map.shape.pointAt(map.turns.last.apexM)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);
      expect(zoomed(tester), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the whole track is one tap from any turn', (
      WidgetTester tester,
    ) async {
      await seedTurns(tester);
      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      final LapLinePainter line = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((CustomPaint c) => c.foregroundPainter)
          .whereType<LapLinePainter>()
          .single;
      await tester.tapAt(
        tester.getTopLeft(find.byType(RlMap)) + line.points[60],
      );
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);
      expect(following(tester), isTrue);
    });
  });

  group('stepping through laps', () {
    /// Three laps of 10 s with telemetry, then one without, and an in lap.
    Future<void> seedSession() async {
      await store.seedLaps(sessionId, <ApiLap>[
        for (final int lap in <int>[1, 2, 3, 4])
          ApiLap.fromJson(
            lapJson(lapNumber: lap, id: 'l$lap', durationMs: 10000),
          ),
        ApiLap.fromJson(
          lapJson(lapNumber: 5, id: 'l5', durationMs: 10000, quality: 'in'),
        ),
      ]);
      for (final int lap in <int>[1, 2, 3, 5]) {
        await store.seedSamples(sessionId, lap, <ApiTelemetrySample>[
          for (final int i in <int>[0, 1])
            ApiTelemetrySample.fromJson(
              sampleJson(
                elapsedS: i * 10,
                lat: 39.23 + i * 0.01,
                lng: -77.97 + i * 0.01,
                lapNumber: lap,
              ),
            ),
        ]);
      }
    }

    Future<void> open(WidgetTester tester, {int lapNumber = 1}) async {
      await seedSession();
      await tester.pumpWidget(host(lapNumber: lapNumber));
      await tester.pump();
      await tester.pump();
    }

    double progress(WidgetTester tester) =>
        tester.widget<RlScrubber>(find.byType(RlScrubber)).progress;
    final Finder playing = find.byIcon(Icons.pause_rounded);

    testWidgets('another lap starts from its beginning, paused or playing', (
      WidgetTester tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(playing);
      await tester.pumpAndSettle();
      expect(progress(tester), greaterThan(0));

      await chooseLap(tester, 'Lap 1', 'Lap 2');
      await tester.pumpAndSettle();
      expect(find.text('Lap 2'), findsOneWidget);
      expect(progress(tester), 0);
      // Paused stays paused.
      expect(playing, findsNothing);
    });

    testWidgets('a finished lap runs into the next, up to the last', (
      WidgetTester tester,
    ) async {
      await open(tester);
      // The speed carries over: 1x to 0.5x to 2x.
      await tester.tap(find.text('1x'));
      await tester.pump();
      await tester.tap(find.text('0.5x'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      // No blank frame between the two.
      expect(find.byType(RlMap), findsOneWidget);
      await tester.pump();
      expect(find.text('Lap 2'), findsOneWidget);
      expect(find.text('2x'), findsOneWidget);
      expect(playing, findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(progress(tester), closeTo(0.6, 0.02));

      await tester.pumpAndSettle();
      expect(find.text('Lap 3'), findsOneWidget);
      expect(playing, findsNothing);
      expect(progress(tester), 1);
    });

    testWidgets('dragging to the end does not change lap', (
      WidgetTester tester,
    ) async {
      await open(tester);
      await tester.drag(find.byType(RlScrubber), const Offset(900, 0));
      await tester.pumpAndSettle();
      expect(find.text('Lap 1'), findsOneWidget);
      expect(progress(tester), 1);
    });

    testWidgets('the replay waits while a lap is being chosen', (
      WidgetTester tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.text('Lap 1'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 20));
      expect(progress(tester), closeTo(0.4, 0.02));
      await tester.tapAt(const Offset(200, 10));
      await tester.pump();
      await tester.pump();
      expect(playing, findsOneWidget);
    });

    testWidgets('the comparison comes back after the lap it is with', (
      WidgetTester tester,
    ) async {
      await open(tester);
      await tester.tap(playing);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.compare_arrows_rounded));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(RlSheet), matching: find.text('Lap 2')),
      );
      await tester.pumpAndSettle();
      final Finder compared = find.bySemanticsLabel(
        RegExp('Compared with Lap 2'),
      );
      expect(compared, findsOneWidget);
      await chooseLap(tester, 'Lap 1', 'Lap 2');
      await tester.pumpAndSettle();
      expect(compared, findsNothing);
      await chooseLap(tester, 'Lap 2', 'Lap 3');
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('Lap 3.*Choose another lap')),
        findsOneWidget,
      );
      expect(compared, findsOneWidget);
    });
  });

  testWidgets('tapping play/pause pauses and resumes playback', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 4000)),
    ]);
    await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
      ),
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 4, lat: 39.24, lng: -77.96, lapNumber: 1),
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pump();
    await tester.pump();

    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();

    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    // Paused: letting fake time pass doesn't move the readout.
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });

  testWidgets('a lap with no recorded telemetry shows the empty state', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000)),
    ]);

    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(<Object?>[
          <String, Object?>{'elapsed_s': <Object?>[]},
        ]),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('No telemetry for this lap'), findsOneWidget);
    expect(find.byType(RlScrubber), findsNothing);
  });

  group('channels', () {
    /// A lap with engine data on every other sample — the sparse shape the
    /// recorder actually writes.
    Future<void> seedWithObd(WidgetTester tester) async {
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
      ]);
      await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(
            elapsedS: 0,
            lat: 39.23,
            lng: -77.97,
            lapNumber: 1,
            speedMph: 40,
            obd: <String, Object?>{'Engine RPM': 3200},
          ),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.24, lng: -77.96, lapNumber: 1),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(
            elapsedS: 2,
            lat: 39.25,
            lng: -77.95,
            lapNumber: 1,
            speedMph: 80,
            obd: <String, Object?>{'Engine RPM': 5400},
          ),
        ),
      ]);
    }

    testWidgets('opens on Drive, with the engine on the dash', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(host(tab: PlaybackTab.drive));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(PlaybackDriveView), findsOneWidget);
      final ({RevBars bars, DashReading reading}) revs = tester
          .widget<RaceDash>(find.byType(RaceDash))
          .revs!;
      final int rpm = int.parse(revs.reading.value.replaceAll(',', ''));
      expect(rpm, greaterThanOrEqualTo(3200));
      expect(revs.bars.at.round(), rpm);
      expect(revs.bars.top, 5400);
      // One lap has one figure for each, and no mark on the bars.
      expect(revs.reading.other, isNull);
      expect(revs.bars.other, isNull);
    });

    testWidgets('a change is kept for its session until the app restarts', (
      WidgetTester tester,
    ) async {
      const String other = 'another-session';
      store = FakeSessionStore(<StoredSession>[
        storedSession(id: sessionId),
        storedSession(id: other),
      ]);
      for (final String id in <String>[sessionId, other]) {
        await store.seedLaps(id, <ApiLap>[
          ApiLap.fromJson(lapJson(lapNumber: 1, id: id, durationMs: 2000)),
        ]);
        await store.seedSamples(id, 1, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(
              elapsedS: 0,
              lat: 39.23,
              lng: -77.97,
              lapNumber: 1,
              accelX: 0.5,
            ),
          ),
          ApiTelemetrySample.fromJson(
            sampleJson(
              elapsedS: 2,
              lat: 39.24,
              lng: -77.96,
              lapNumber: 1,
              accelX: -0.5,
            ),
          ),
        ]);
      }
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      // What an earlier version kept between launches.
      await prefs.setString('playback.tab', 'graphs');
      await prefs.setString('playback.channels', '["altitude"]');
      await prefs.setString('playback.mapChannel', 'pace');

      Future<void> open(String id) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              sessionStoreProvider.overrideWithValue(store),
              trackStoreProvider.overrideWithValue(FakeTrackStore()),
              httpServiceProvider.overrideWithValue(
                ScriptedHttpService(<Object?>[]),
              ),
              keyValueStoreProvider.overrideWithValue(prefs),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: LapPlaybackScreen(
                key: ValueKey<String>(id),
                sessionId: id,
                lapNumber: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      List<String> plotted() => <String>[
        for (final PlaybackChannel c
            in tester
                .widget<PlaybackLanes>(find.byType(PlaybackLanes))
                .channels)
          c.id,
      ];
      const List<String> handling = <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
        PlaybackChannel.longitudinalGId,
      ];
      final Finder braking = find.text('Braking');

      Future<void> expectDefaults(String id) async {
        await open(id);
        expect(find.byType(PlaybackDriveView), findsOneWidget);
        await showGraphs(tester);
        await tester.pumpAndSettle();
        expect(plotted(), handling);
        expect(braking, findsNothing);
        // The lane, and the key to the map's colours.
        expect(find.text('Speed'), findsNWidgets(2));
      }

      await expectDefaults(sessionId);
      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Braking and acceleration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graph'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elevation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      final List<String> chosen = plotted();
      expect(chosen, isNot(handling));
      expect(braking, findsOneWidget);

      await expectDefaults(other);

      await open(sessionId);
      expect(plotted(), chosen);
      expect(braking, findsOneWidget);

      // A new scope over the same storage is the app started again.
      await tester.pumpWidget(const SizedBox.shrink());
      await expectDefaults(sessionId);
    });

    testWidgets('Display opens on Map, with Speed first', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(host(tab: PlaybackTab.graphs));
      await tester.pumpAndSettle();
      Finder inSheet(String text) => find.descendant(
        of: find.byType(PlaybackDisplaySheet),
        matching: find.text(text),
      );
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.bySemanticsLabel('Display'));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(inSheet('Speed')).dy,
          lessThan(tester.getTopLeft(inSheet('Braking and acceleration')).dy),
        );
        await tester.tap(inSheet('Graph'));
        await tester.pumpAndSettle();
        expect(inSheet('Handling'), findsOneWidget);
        await tester.tap(inSheet('Done'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('Drive makes do with speed when that is all a lap has', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedTwoSampleLap();
      await tester.pumpWidget(host(tab: PlaybackTab.drive));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.byKey(RaceDash.revsKey), findsNothing);
      expect(find.byType(GMeter), findsNothing);
      // Under the presets, even though the dial has it too.
      expect(find.text('Speed'), findsOneWidget);
    });

    testWidgets('very large type leaves the Drive tab its road', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await seedWithObd(tester);
      await tester.pumpWidget(host(tab: PlaybackTab.drive));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      final Rect time = tester.getRect(
        find.byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.label == 'Lap time',
        ),
      );
      final Rect dial = tester.getRect(find.byType(RaceDash));
      expect(time.bottom, lessThan(dial.top));
    });

    testWidgets('one map colour is used on every tab', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(
        host(tab: PlaybackTab.drive, mapChannel: PlaybackChannel.speedId),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final AppPalette palette = tester
          .element(find.byType(PlaybackDriveView))
          .palette;
      final List<Color> drive = <Color>[
        for (final LapInk ink
            in tester
                .widget<PlaybackDriveView>(find.byType(PlaybackDriveView))
                .inks)
          ink.color,
      ];
      expect(drive, contains(palette.channelRampCool));
      expect(drive, contains(palette.channelRampHot));

      await showGraphs(tester);
      expect(<Color>[
        for (final LapInk ink
            in tester.widget<LapShapeView>(find.byType(LapShapeView)).inks)
          ink.color,
      ], drive);
      // The lane, and the key to the colours.
      expect(find.text('Speed'), findsNWidgets(2));
    });

    testWidgets('every graph is the same height', (WidgetTester tester) async {
      await seedWithObd(tester);
      await tester.pumpWidget(
        host(graphs: <String>['speed', 'accelX', 'accelY']),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);
      double top(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(
        top('Long G') - top('Speed'),
        closeTo(top('Lat G') - top('Long G'), 0.5),
      );
    });

    testWidgets('the graphs have a view of their own', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .where((CustomPaint c) => c.foregroundPainter is LapLinePainter),
        hasLength(1),
      );
      expect(find.byType(PlaybackLanes), findsNothing);
      await showGraphs(tester);
      expect(find.byType(RlMap), findsNothing);
      // Speed is on by default, so there is something to draw immediately.
      expect(find.byType(PlaybackLanes), findsOneWidget);
    });

    testWidgets('fits a small phone without the page scrolling', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedWithObd(tester);
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      // A scroll around the map would steal its pans, and it never gives up
      // half the height.
      final Finder map = find.byType(RlMap);
      expect(
        find.ancestor(of: map, matching: find.byType(SingleChildScrollView)),
        findsNothing,
      );
      expect(
        tester.getSize(map).height,
        greaterThanOrEqualTo(
          tester.getSize(find.byType(PlaybackViewport)).height / 2,
        ),
      );
      // The toggles float on the map; speed rides the transport row.
      for (final Type toggle in <Type>[
        PlaybackFollowToggle,
        PlaybackMapToggle,
      ]) {
        final Rect button = tester.getRect(find.byType(toggle));
        expect(
          tester.getRect(map).expandToInclude(button),
          tester.getRect(map),
        );
      }
      // Compare sits in line with the lap's name, clear of it.
      final Rect compare = tester.getRect(find.bySemanticsLabel('Compare'));
      expect(
        compare.left,
        greaterThanOrEqualTo(tester.getRect(find.text('Lap 1')).right),
      );
      expect(find.byType(PlaybackSpeedChip), findsOneWidget);
    });

    testWidgets('three graphs fit a small phone with nothing to scroll', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedWithObd(tester);
      await tester.pumpWidget(
        host(graphs: <String>['speed', 'accelX', 'accelY']),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);

      expect(
        tester.widget<PlaybackLanes>(find.byType(PlaybackLanes)).channels,
        hasLength(3),
      );
      final ScrollableState scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(RlScrollCue),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scroll.position.maxScrollExtent, 0);
    });

    testWidgets('a bar shows when the graphs scroll', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await seedWithObd(tester);
      await tester.pumpWidget(
        host(graphs: <String>['speed', 'accelX', 'accelY']),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);

      final Finder bar = find.descendant(
        of: find.byType(RlScrollCue),
        matching: find.byType(RawScrollbar),
      );
      final RawScrollbar shown = tester.widget<RawScrollbar>(bar);
      expect(shown.thumbVisibility, isTrue);
      expect(shown.controller!.position.maxScrollExtent, greaterThan(0));
    });

    testWidgets(
      'the playhead follows a swipe over the whole lap, from anywhere',
      (WidgetTester tester) async {
        await seedWithObd(tester);
        await tester.pumpWidget(host());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await showGraphs(tester);
        double progress() =>
            tester.widget<RlScrubber>(find.byType(RlScrubber)).progress;

        await tester.tap(find.byIcon(Icons.pause_rounded));
        await tester.pumpAndSettle();
        tester.widget<RlScrubber>(find.byType(RlScrubber)).onScrub(0.5);
        await tester.pumpAndSettle();
        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(LapPlaybackScreen)),
        );
        final List<String>? before = container
            .read(playbackChoicesProvider(sessionId))
            .graphs;
        final Rect lanes = tester.getRect(find.byType(PlaybackLanes));
        final double plot = lanes.width - LaneGuide.left - LaneGuide.right;
        final Offset middle = Offset(
          lanes.left + LaneGuide.left + plot / 2,
          lanes.top + 60,
        );
        Future<void> swipe(Offset from, double by) async {
          // The first of a drag goes on telling it from a tap.
          await tester.dragFrom(
            from,
            Offset(plot * by + kDragSlopDefault * by.sign, 0),
          );
          await tester.pumpAndSettle();
        }

        // From the playhead itself, and from a lane's name.
        await swipe(middle, 0.2);
        expect(progress(), closeTo(0.7, 0.01));
        await swipe(tester.getCenter(find.text('Lat G')), -0.3);
        expect(progress(), closeTo(0.4, 0.01));
        await tester.tapAt(middle + Offset(plot / 4, 0));
        await tester.pumpAndSettle();
        expect(progress(), closeTo(0.75, 0.01));
        expect(
          container.read(playbackChoicesProvider(sessionId)).graphs,
          before,
        );
      },
    );

    testWidgets('a lap with no engine data still plots speed', (
      WidgetTester tester,
    ) async {
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
      ]);
      await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.24, lng: -77.96, lapNumber: 1),
        ),
      ]);
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);

      // Built-ins are recorded on every session ever driven, so a lap from
      // before any adapter existed is not an empty screen.
      expect(find.byType(PlaybackLanes), findsOneWidget);
      expect(find.text('Speed'), findsWidgets);
    });

    Finder inSheet(String text) => find.descendant(
      of: find.byType(PlaybackDisplaySheet),
      matching: find.text(text),
    );

    List<String> plotted(WidgetTester tester) => <String>[
      for (final PlaybackChannel c
          in tester.widget<PlaybackLanes>(find.byType(PlaybackLanes)).channels)
        c.id,
    ];

    testWidgets('opens on the first preset the lap can fill', (
      WidgetTester tester,
    ) async {
      await seedTwoSampleLap();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await showGraphs(tester);

      expect(plotted(tester), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
        PlaybackChannel.longitudinalGId,
      ]);

      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      await tester.tap(inSheet('Graph'));
      await tester.pumpAndSettle();
      // Nothing from the engine, so none of its presets either.
      expect(inSheet('Shifting'), findsNothing);
      expect(inSheet('Temperatures'), findsNothing);
      expect(inSheet('Handling'), findsOneWidget);
      expect(inSheet('Elevation'), findsOneWidget);
    });

    testWidgets('a fourth graph waits until one is put back', (
      WidgetTester tester,
    ) async {
      await seedTwoSampleLap();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await showGraphs(tester);
      final List<String> handling = plotted(tester);

      await openCustom(tester);
      for (final String name in <String>['Speed', 'Lat G', 'Long G']) {
        await tester.tap(inSheet(name));
        await tester.pumpAndSettle();
      }
      expect(find.text('3 of 3'), findsOneWidget);
      await tester.tap(inSheet('Altitude'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('3 of 3'), findsOneWidget);

      await tester.tap(inSheet('Lat G'));
      await tester.pumpAndSettle();
      await tester.tap(inSheet('Altitude'));
      await tester.pumpAndSettle();
      // Not until Done.
      expect(plotted(tester), handling);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(plotted(tester), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.longitudinalGId,
        PlaybackChannel.altitudeId,
      ]);
    });

    testWidgets('every graph can be taken down', (WidgetTester tester) async {
      await seedTwoSampleLap();
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await showGraphs(tester);
      // The one that is up already: tapping it takes it down.
      await pickGraphs(tester, 'Handling');

      expect(find.byType(PlaybackLanes), findsNothing);
      expect(find.textContaining('No graphs up'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the display button works from the first frame of the lap', (
      WidgetTester tester,
    ) async {
      await seedTwoSampleLap();
      await tester.pumpWidget(host());
      for (int i = 0; i < 10; i++) {
        await tester.pump();
        if (find.byType(RlMap).evaluate().isNotEmpty) break;
      }

      expect(
        tester
            .widget<RlIconButton>(
              find.byWidgetPredicate(
                (Widget w) => w is RlIconButton && w.semanticLabel == 'Display',
              ),
            )
            .onPressed,
        isNotNull,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('the picker lists the engine channels the lap captured', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);

      await openCustom(tester);
      expect(inSheet('RPM'), findsOneWidget);
      // And the built-ins, which every lap has.
      expect(inSheet('Lat G'), findsOneWidget);
      await tester.tap(inSheet('RPM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      // The lap has played to its end, where the last reading was 5400.
      expect(find.textContaining('5400'), findsWidgets);
    });

    testWidgets('holding a lane lifts it, and dragging restacks the graphs', (
      WidgetTester tester,
    ) async {
      await seedWithObd(tester);
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await showGraphs(tester);

      final List<String> before = plotted(tester);
      // Nothing draws a grip: a held lane is its own handle.
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.grip,
        ),
        findsNothing,
      );

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(LapPlaybackScreen)),
      );
      expect(before.first, PlaybackChannel.speedId);

      final Finder lanes = find.byType(ReorderableDelayedDragStartListener);
      await tester.ensureVisible(lanes.first);
      await tester.pumpAndSettle();
      final double scrubbedTo = tester
          .widget<RlScrubber>(find.byType(RlScrubber))
          .progress;

      // Hold the top lane until it lifts, then pull it past the next one.
      final TestGesture drag = await tester.startGesture(
        tester.getCenter(lanes.first),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      for (int i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();

      final List<String> after = container
          .read(playbackChoicesProvider(sessionId))
          .graphs!;
      expect(after.first, isNot(PlaybackChannel.speedId));
      expect(after.toSet(), before.toSet());
      // A hold is a reorder, never a scrub.
      expect(
        tester.widget<RlScrubber>(find.byType(RlScrubber)).progress,
        scrubbedTo,
      );
    });
  });
}
