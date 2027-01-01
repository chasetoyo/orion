import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/drive_trace.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_choices_controller.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_route_mark.dart';
import 'package:orion/features/sessions/presentation/widgets/lane_guide.dart';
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
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_scrubber.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/playback_opened_on.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('DriveReplay', () {
    DriveReplay replay([Map<String, Object?>? json]) => DriveReplay.of(
      StoredSample.fromColumns(sessionId, json ?? driveColumnsJson()),
    )!;
    PlaybackChannel channel(DriveReplay of, String id) =>
        of.available.firstWhere((PlaybackChannel c) => c.id == id);

    test('reads each channel on the drive\'s own clock, nulls kept', () {
      final DriveReplay drive = replay();
      final DriveTrace trace = drive.whole(drive.available);

      expect(trace.elapsedS, <double>[0, 60, 120, 600]);
      expect(trace.values[PlaybackChannel.speedId], <double?>[0, 40, 74, 30]);
      // Signed, as the G meter needs to tell left from right.
      expect(trace.values[PlaybackChannel.lateralGId], <double?>[
        0,
        -0.3,
        0.6,
        0.1,
      ]);
      // No reading is a break, never a zero.
      expect(trace.values['Engine RPM'], <double?>[null, null, 4200, 2100]);
    });

    test('an engine reading holds between samples but not past a dropout', () {
      final DriveReplay drive = replay(<String, Object?>{
        'elapsed_s': <double>[0, 1, 5, 6],
        'obd': <String, Object?>{
          'Engine RPM': <double?>[900, null, null, null],
        },
      });
      expect(drive.valuesOf(channel(drive, 'Engine RPM')), <double?>[
        900,
        900,
        900,
        null,
      ]);
    });

    test('a long drive is thinned without losing its peaks', () {
      const int count = 30000;
      final DriveReplay drive = replay(<String, Object?>{
        'elapsed_s': <double>[for (int i = 0; i < count; i++) i / 10],
        'speed_mph': <double>[
          for (int i = 0; i < count; i++) i == 12345 ? 140 : 50,
        ],
        'accel_x': <double>[
          for (int i = 0; i < count; i++) i == 23456 ? -1.2 : 0,
        ],
      });
      final List<PlaybackChannel> shown = <PlaybackChannel>[
        channel(drive, PlaybackChannel.speedId),
        channel(drive, PlaybackChannel.longitudinalGId),
      ];
      final DriveTrace trace = drive.whole(shown);
      expect(trace.elapsedS.length, lessThanOrEqualTo(2002));
      expect(trace.elapsedS.last, (count - 1) / 10);
      expect(trace.values[PlaybackChannel.speedId], contains(140));
      expect(trace.values[PlaybackChannel.longitudinalGId], contains(-1.2));

      // Close up, every sample is there, on the whole drive's clock.
      final DriveTrace near = drive.near(shown, 1234, windowS: 60);
      expect(near.elapsedS.first, 0);
      expect(near.elapsedS.last, trace.elapsedS.last);
      for (final double t in <double>[1204, 1234, 1264]) {
        final int i = near.elapsedS.indexWhere((double s) => s >= t);
        expect(near.elapsedS[i] - near.elapsedS[i - 1], closeTo(0.1, 0.001));
      }
      // Nothing is drawn to the ends of the drive from there.
      expect(near.values[PlaybackChannel.speedId]!.first, isNull);
      expect(near.values[PlaybackChannel.speedId]!.last, isNull);
    });

    test('a drive of fewer than two samples has nothing to replay', () {
      expect(DriveReplay.of(const <StoredSample>[]), isNull);
    });

    /// Up a road at 10 m/s, a minute stopped at a light, and on again, with
    /// the receiver wandering two metres about all the while.
    Map<String, Object?> stopAtLight() {
      double north(int s) => s < 30
          ? s * 10
          : s < 90
          ? 300
          : 300 + (s - 90) * 10;
      return <String, Object?>{
        'elapsed_s': <double>[for (int s = 0; s <= 120; s++) s.toDouble()],
        'gps_update': <bool>[for (int s = 0; s <= 120; s++) true],
        'lat': <double>[
          for (int s = 0; s <= 120; s++)
            (north(s) + (s >= 30 && s < 90 ? 2 * math.sin(s * 2.4) : 0)) /
                111195,
        ],
        'lng': <double>[
          for (int s = 0; s <= 120; s++)
            (s >= 30 && s < 90 ? 2 * math.cos(s * 2.4) : 0) / 111195,
        ],
        'speed_mph': <double>[
          for (int s = 0; s <= 120; s++) s >= 30 && s < 90 ? 0.4 : 22,
        ],
      };
    }

    test('a car stopped at a light keeps still and keeps its heading', () {
      final DriveReplay drive = replay(stopAtLight());
      expect(drive.motion.metres.last, closeTo(600, 8));
      expect(
        drive.motion.metresAt(85) - drive.motion.metresAt(35),
        lessThan(5),
      );
      for (double t = 35; t < 85; t += 5) {
        final Offset heading = drive.drive!.line.headingAt(
          drive.motion.metresAt(t),
        );
        expect(heading.dy, lessThan(-0.9), reason: 'at $t s');
      }
    });

    test('a drive that ends back home does not go round again', () {
      final DriveReplay drive = replay(<String, Object?>{
        'elapsed_s': <double>[for (int s = 0; s <= 60; s++) s.toDouble()],
        'gps_update': <bool>[for (int s = 0; s <= 60; s++) true],
        'lat': <double>[
          for (int s = 0; s <= 60; s++)
            100 * math.sin(2 * math.pi * s / 60) / 111195,
        ],
        'lng': <double>[
          for (int s = 0; s <= 60; s++)
            100 * math.cos(2 * math.pi * s / 60) / 111195,
        ],
        'speed_mph': <double>[for (int s = 0; s <= 60; s++) 23],
      });
      expect(drive.drive!.line.joins, isFalse);
      expect(drive.drive!.line.reaches(drive.motion.metres.last + 5), isFalse);
    });

    test('the route breaks where the signal went, and nowhere else', () {
      final DriveRoute route = replay(<String, Object?>{
        'elapsed_s': <double>[0, 1, 2, 3, 40, 41, 42],
        'gps_update': <bool>[for (int i = 0; i < 7; i++) true],
        'lat': <double>[
          for (final int m in <int>[0, 20, 40, 60, 700, 720, 740]) m / 111195,
        ],
        'lng': <double>[for (int i = 0; i < 7; i++) 0],
        'speed_mph': <double>[for (int i = 0; i < 7; i++) 45],
      }).route;
      expect(
        <int>[
          for (int i = 1; i < route.elapsedS.length; i++)
            if (route.elapsedS[i] - route.elapsedS[i - 1] > route.gapS)
              route.samples[i],
        ],
        <int>[4],
      );
    });
  });

  group('dropoutGapS', () {
    test('is the raw-sample threshold on a dense trace', () {
      expect(dropoutGapS(<double>[0, 1, 2, 3, 20]), driveGapS);
    });

    test('scales with a sparse trace so its ordinary spacing is not a gap', () {
      // Points a minute apart, one jump of eight minutes.
      final double gap = dropoutGapS(<double>[0, 60, 120, 600]);
      expect(gap, 240);
      expect(60 < gap && 480 > gap, isTrue);
    });
  });

  // Figures from a real session recorded by a RaceBox in a parked car.
  group('a parked car', () {
    double drawnFraction(String id, List<double?> values) {
      final (double lo, double hi) = laneScale(
        <PlaybackChannel>[
          ...PlaybackChannel.builtIns,
          PlaybackChannel.engine(id),
        ].firstWhere((PlaybackChannel c) => c.id == id),
        values,
      )!;
      final List<double> v = values.whereType<double>().toList()..sort();
      expect(lo, lessThanOrEqualTo(v.first));
      expect(hi, greaterThanOrEqualTo(v.last));
      return (v.last - v.first) / (hi - lo);
    }

    test('keeps sensor noise a flat line', () {
      expect(drawnFraction('speed', <double?>[0.002, 0.132]), lessThan(0.05));
      expect(
        drawnFraction(PlaybackChannel.longitudinalGId, <double?>[
          -0.048,
          -0.045,
        ]),
        lessThan(0.05),
      );
      expect(
        drawnFraction('Throttle (%)', <double?>[null, 13.33, 13.73]),
        lessThan(0.05),
      );
      expect(drawnFraction('Engine RPM', <double?>[703, 710]), lessThan(0.15));
    });

    test('leaves real driving filling the lane', () {
      expect(drawnFraction('speed', <double?>[0, 74]), 1);
      expect(
        drawnFraction(PlaybackChannel.longitudinalGId, <double?>[-0.9, 0.5]),
        1,
      );
      expect(laneScale(PlaybackChannel.builtIns.first, <double?>[null]), null);
    });

    testWidgets('draws its route as a spot, and a real one at full size', (
      WidgetTester tester,
    ) async {
      Future<double> drawnSpan(List<GeoPoint> positions) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Center(
              child: SizedBox(
                width: 300,
                height: 200,
                child: DriveRouteMark(
                  positions: positions,
                  elapsedS: const <double>[0, 1],
                  maxGapS: 5,
                ),
              ),
            ),
          ),
        );
        final DriveRoutePainter painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((CustomPaint c) => c.painter)
            .whereType<DriveRoutePainter>()
            .single;
        final Offset Function(Offset) at = painter.fitTo(const Size(300, 200))!;
        return (at(painter.points.last) - at(painter.points.first)).distance;
      }

      expect(
        await drawnSpan(const <GeoPoint>[
          GeoPoint(latitude: 33.7733739, longitude: -117.8109314),
          GeoPoint(latitude: 33.7733749, longitude: -117.8109290),
        ]),
        lessThan(2),
      );
      expect(
        await drawnSpan(const <GeoPoint>[
          GeoPoint(latitude: 33.77, longitude: -117.82),
          GeoPoint(latitude: 33.77, longitude: -117.80),
        ]),
        closeTo(300 - AppSpacing.xl * 2, 0.5),
      );
    });
  });

  test('laneWindow holds all of it still, and runs close in', () {
    expect(laneWindow(600, 10, 600, zoom: 0), (0, 600));
    expect(laneWindow(600, 590, 600, zoom: 0), (0, 600));
    expect(laneWindow(600, 300, 60, zoom: 1), (270, 330));
    expect(laneWindow(600, 0, 60, zoom: 1), (-30, 30));
    expect(laneWindow(600, 600, 60, zoom: 1), (570, 630));
  });

  group('DriveReplayScreen', () {
    late FakeSessionStore store;
    late FakeMapTileSource roads;

    setUp(() {
      roads = FakeMapTileSource();
      store = FakeSessionStore(<StoredSession>[
        storedSession(
          id: sessionId,
          trackName: null,
          sessionType: SessionType.freeDrive,
        ),
      ]);
    });

    Widget host(Object? trace, {PlaybackTab? tab}) {
      return ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              const <Object?>[],
              routes: <String, Object?>{'/samples': trace},
            ),
          ),
          roadMapTileSourceProvider.overrideWith(
            (Ref ref, Brightness brightness) => roads,
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          if (tab != null) playbackOpenedOn(tab: tab),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const DriveReplayScreen(sessionId: sessionId),
        ),
      );
    }

    Future<void> open(WidgetTester tester, {PlaybackTab? tab}) async {
      await tester.pumpWidget(host(driveColumnsJson(), tab: tab));
      // It plays as soon as it is in, so it never settles until paused.
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> pause(WidgetTester tester) async {
      await tester.tap(find.bySemanticsLabel('Pause'));
      await tester.pumpAndSettle();
    }

    double seconds(WidgetTester tester) =>
        tester.widget<RlScrubber>(find.byType(RlScrubber)).progress * 600;

    testWidgets('opens on the road, playing, as a lap does', (
      WidgetTester tester,
    ) async {
      await open(tester);

      expect(find.text('Replay'), findsOneWidget);
      expect(find.text('Free drive'), findsOneWidget);
      expect(find.byType(PlaybackDriveView), findsOneWidget);
      expect(find.byType(RaceDash), findsOneWidget);
      expect(find.text('Drive'), findsOneWidget);
      expect(find.text('Graphs'), findsOneWidget);
      expect(find.text('Map'), findsNothing);
      // Nothing that needs a lap.
      expect(find.bySemanticsLabel('Compare'), findsNothing);
      expect(find.text('Line'), findsNothing);

      final double before = seconds(tester);
      await tester.pump(const Duration(seconds: 20));
      expect(seconds(tester), closeTo(before + 20, 0.5));
      await pause(tester);
    });

    testWidgets('shows the time of day and how far it has come', (
      WidgetTester tester,
    ) async {
      await open(tester);
      await pause(tester);
      final DriveMoment start = tester
          .widget<PlaybackDriveView>(find.byType(PlaybackDriveView))
          .moment!;
      expect(start.detail, '0.00 mi');

      tester.widget<RlScrubber>(find.byType(RlScrubber)).onScrub(0.5);
      await tester.pumpAndSettle();
      final DriveMoment later = tester
          .widget<PlaybackDriveView>(find.byType(PlaybackDriveView))
          .moment!;
      expect(later.time, isNot(start.time));
      expect(later.detail, isNot(start.detail));
      expect(find.text(later.time), findsOneWidget);
      expect(find.text(later.detail), findsOneWidget);
    });

    testWidgets('the route follows the car, and a drag lets go', (
      WidgetTester tester,
    ) async {
      await open(tester, tab: PlaybackTab.graphs);
      await pause(tester);
      // Out to the whole drive first.
      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();

      DriveRoutePainter painter() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((CustomPaint c) => c.foregroundPainter)
          .whereType<DriveRoutePainter>()
          .single;
      double span() => (painter().points[1] - painter().points[0]).distance;
      Offset car() {
        final DriveRoutePainter p = painter();
        return Offset.lerp(
          p.points[p.carIndex!],
          p.points[p.carIndex! + 1],
          p.carFraction,
        )!;
      }

      final Offset centre = tester
          .getSize(find.byType(RlMap))
          .center(Offset.zero);
      final double framed = span();

      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      expect(span(), greaterThan(framed * 1.5));
      expect((car() - centre).distance, lessThan(1));

      final int from = painter().carIndex!;
      final double fraction = painter().carFraction;
      await tester.tap(find.bySemanticsLabel('Play'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(
        painter().carIndex! + painter().carFraction,
        greaterThan(from + fraction + 0.1),
      );
      expect((car() - centre).distance, lessThan(1));

      final double zoomed = span();
      await pause(tester);
      await tester.drag(find.byType(RlMap), const Offset(0, 100));
      await tester.pump();
      expect(
        tester
            .widget<PlaybackFollowToggle>(find.byType(PlaybackFollowToggle))
            .following,
        isFalse,
      );
      expect(span(), closeTo(zoomed, 0.5));
      // The graphs stay close in on it, and one tap brings the map back.
      double windowS() =>
          tester.widget<PlaybackLanes>(find.byType(PlaybackLanes)).windowS;
      expect(windowS(), closeTo(60, 0.001));
      await tester.tap(find.byType(PlaybackFollowToggle));
      await tester.pumpAndSettle();
      expect((car() - centre).distance, lessThan(1));
      expect(windowS(), closeTo(60, 0.001));
    });

    testWidgets('is on the roads, with every credit', (
      WidgetTester tester,
    ) async {
      await open(tester, tab: PlaybackTab.graphs);
      await pause(tester);

      expect(find.byType(PlaybackMapToggle), findsNothing);
      final RlMap map = tester.widget<RlMap>(find.byType(RlMap));
      expect(map.showTiles, isTrue);
      expect(map.tiles, roads);
      // Showing all three is a condition of the map.
      expect(find.text('OpenFreeMap'), findsOneWidget);
      expect(find.text('© OpenMapTiles'), findsOneWidget);
      expect(find.text('© OpenStreetMap'), findsOneWidget);
      // One under the other in the corner, not out across the map.
      final List<Rect> credits = <Rect>[
        for (final String credit in <String>[
          'OpenFreeMap',
          '© OpenMapTiles',
          '© OpenStreetMap',
        ])
          tester.getRect(find.text(credit)),
      ];
      for (int i = 1; i < credits.length; i++) {
        expect(credits[i].top, greaterThanOrEqualTo(credits[i - 1].bottom));
        expect(credits[i].right, closeTo(credits[0].right, 0.5));
      }
      expect(
        tester.getRect(find.byType(RlMap)).right - credits[0].right,
        lessThan(AppSpacing.xl),
      );
    });

    testWidgets(
      'a swipe pans the graphs close in, and moves the playhead over all',
      (WidgetTester tester) async {
        await open(tester, tab: PlaybackTab.graphs);
        await pause(tester);
        PlaybackLanes lanes() =>
            tester.widget<PlaybackLanes>(find.byType(PlaybackLanes));
        final Rect box = tester.getRect(find.byType(PlaybackLanes));
        final double width = box.width - LaneGuide.left - LaneGuide.right;
        final Offset middle = Offset(
          box.left + LaneGuide.left + width / 2,
          box.bottom - 24,
        );
        Future<void> swipe(double by) async {
          // The first of a drag goes on telling it from a tap.
          await tester.dragFrom(
            middle,
            Offset(by + kDragSlopDefault * by.sign, 0),
          );
          await tester.pumpAndSettle();
        }

        expect(lanes().windowS, closeTo(60, 0.001));
        final double start = seconds(tester);
        // The line follows the finger, so pulling it left moves time on.
        await swipe(-width / 2);
        expect(seconds(tester), closeTo(start + 30, 0.5));
        await swipe(width / 4);
        expect(seconds(tester), closeTo(start + 15, 0.5));
        await swipe(width);
        expect(seconds(tester), 0);

        // All of it is on screen, so the playhead is what follows the finger.
        await tester.tap(find.byType(PlaybackFollowToggle));
        await tester.pumpAndSettle();
        expect(lanes().windowS, closeTo(600, 0.001));
        await swipe(width / 2);
        expect(seconds(tester), closeTo(300, 5));
        await swipe(-width / 4);
        expect(seconds(tester), closeTo(150, 5));
        await tester.tapAt(middle);
        await tester.pumpAndSettle();
        expect(seconds(tester), closeTo(300, 1));
      },
    );

    testWidgets('the map is about half the screen, over every graph', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = const Size(402, 874)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, tab: PlaybackTab.graphs);
      await pause(tester);

      final Finder map = find.byType(RlMap);
      expect(tester.getSize(map).height, greaterThan(874 * 0.4));
      // A scroll around the map would steal its pans.
      expect(
        find.ancestor(of: map, matching: find.byType(Scrollable)),
        findsNothing,
      );
      final Rect lanes = tester.getRect(find.byType(PlaybackLanes));
      expect(lanes.top, greaterThan(tester.getRect(map).bottom));
      for (final String graph in <String>['Speed', 'Lat G', 'Long G']) {
        final Finder name = find.descendant(
          of: find.byType(PlaybackLanes),
          matching: find.text(graph),
        );
        expect(
          tester.getRect(name).bottom,
          lessThan(tester.getRect(find.byType(RlScrubber)).top),
        );
      }
    });

    testWidgets('graphs are picked under Display, by preset or one by one', (
      WidgetTester tester,
    ) async {
      await open(tester, tab: PlaybackTab.graphs);
      await pause(tester);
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
      expect(plotted(), handling);
      expect(find.text('Custom'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graph'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shifting'));
      await tester.pumpAndSettle();
      expect(plotted(), <String>[PlaybackChannel.speedId, 'Engine RPM']);

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RPM').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Altitude'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(plotted(), <String>['Engine RPM', PlaybackChannel.altitudeId]);
    });

    testWidgets('the map is coloured by speed until braking is chosen', (
      WidgetTester tester,
    ) async {
      await open(tester, tab: PlaybackTab.graphs);
      await pause(tester);
      expect(find.text('Braking'), findsNothing);
      expect(find.text('74 mph'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      // A drive has no lap timing to colour by.
      expect(find.text('Lap time'), findsNothing);
      await tester.tap(find.text('Braking and acceleration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Braking'), findsOneWidget);
      expect(find.text('74 mph'), findsNothing);
    });

    testWidgets('a drive with no positions says there is nothing to replay', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(<String, Object?>{
          'session_id': sessionId,
          'elapsed_s': <Object?>[],
        }),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RlEmptyState), findsOneWidget);
      expect(find.text('Nothing to replay'), findsOneWidget);
    });
  });
}
