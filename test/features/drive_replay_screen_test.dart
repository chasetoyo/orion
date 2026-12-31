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
import 'package:orion/features/sessions/application/playback_view_controller.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_route_mark.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_controls.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_lanes.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_scrubber.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('driveTraceFrom', () {
    List<StoredSample> samples([Map<String, Object?>? json]) =>
        StoredSample.fromColumns(sessionId, json ?? driveColumnsJson());

    test('maps each trace id to its playback channel, nulls kept', () {
      final DriveTrace trace = driveTraceFrom(samples(), <String>[
        'lat_g',
        'obd:Engine RPM',
        'obd:Never Logged',
      ]);

      // On the drive's own clock, from its first point.
      expect(trace.elapsedS, <double>[0, 60, 120, 600]);
      expect(trace.values[PlaybackChannel.speedId], <double?>[0, 40, 74, 30]);
      expect(trace.values[PlaybackChannel.lateralGId], <double?>[
        0,
        0.3,
        0.6,
        0.1,
      ]);
      // No reading is a break, never a zero.
      expect(trace.values['Engine RPM'], <double?>[null, null, 4200, 2100]);
      expect(trace.values.containsKey('Never Logged'), isFalse);
    });

    test('an engine reading holds between samples but not past a dropout', () {
      final DriveTrace trace = driveTraceFrom(
        samples(<String, Object?>{
          'elapsed_s': <double>[0, 1, 5, 6],
          'obd': <String, Object?>{
            'Engine RPM': <double?>[900, null, null, null],
          },
        }),
        <String>['obd:Engine RPM'],
      );
      expect(trace.values['Engine RPM'], <double?>[900, 900, 900, null]);
    });

    test('a long drive is thinned without losing its peaks', () {
      const int count = 30000;
      final DriveTrace trace = driveTraceFrom(
        samples(<String, Object?>{
          'elapsed_s': <double>[for (int i = 0; i < count; i++) i / 10],
          'speed_mph': <double>[
            for (int i = 0; i < count; i++) i == 12345 ? 140 : 50,
          ],
          'accel_x': <double>[
            for (int i = 0; i < count; i++) i == 23456 ? -1.2 : 0,
          ],
        }),
        <String>['speed', 'long_g'],
      );
      expect(trace.positions.length, lessThanOrEqualTo(2002));
      expect(trace.elapsedS.last, (count - 1) / 10);
      expect(trace.values[PlaybackChannel.speedId], contains(140));
      expect(trace.values[PlaybackChannel.longitudinalGId], contains(-1.2));
    });

    test('an empty trace has nothing to replay', () {
      final DriveTrace trace = driveTraceFrom(const <StoredSample>[], <String>[
        'speed',
      ]);
      expect(trace.positions, isEmpty);
      expect(trace.values, isEmpty);
    });
  });

  group('driveChannels', () {
    test('reads the summary list, engine channels after the built-ins', () {
      final List<PlaybackChannel> channels = driveChannels(<String>[
        'speed',
        'obd:Engine RPM',
        'altitude',
        'accel_z',
        'mystery',
      ]);
      expect(channels.map((PlaybackChannel c) => c.id), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.altitudeId,
        PlaybackChannel.verticalGId,
        'Engine RPM',
      ]);
    });

    test('falls back to the three built-ins on an older summary', () {
      expect(
        driveChannels(null).map((PlaybackChannel c) => c.traceId),
        <String>['speed', 'lat_g', 'long_g'],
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
        PlaybackChannel.fromTraceId(id)!,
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
        drawnFraction('long_g', <double?>[-0.048, -0.045]),
        lessThan(0.05),
      );
      expect(
        drawnFraction('obd:Throttle (%)', <double?>[null, 13.33, 13.73]),
        lessThan(0.05),
      );
      expect(
        drawnFraction('obd:Engine RPM', <double?>[703, 710]),
        lessThan(0.15),
      );
    });

    test('leaves real driving filling the lane', () {
      expect(drawnFraction('speed', <double?>[0, 74]), 1);
      expect(drawnFraction('long_g', <double?>[-0.9, 0.5]), 1);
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

  test('laneWindow centres on the playhead and stops at both ends', () {
    expect(laneWindow(600, 300, 60), (270, 330));
    expect(laneWindow(600, 10, 60), (0, 60));
    expect(laneWindow(600, 599, 60), (540, 600));
    expect(laneWindow(600, 300, null), (0, 600));
    expect(laneWindow(32, 16, 60), (0, 32));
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

    Widget host(Object? trace, {KeyValueStore? prefs}) {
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
          keyValueStoreProvider.overrideWithValue(
            prefs ?? InMemoryKeyValueStore(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const DriveReplayScreen(sessionId: sessionId),
        ),
      );
    }

    testWidgets('plays the drive with the chosen channels under the map', (
      WidgetTester tester,
    ) async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString('playback.channels', '["speed","accelY","accelX"]');
      await tester.pumpWidget(host(driveColumnsJson(), prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('Replay'), findsOneWidget);
      expect(find.text('Free drive'), findsOneWidget);
      // Three channels, three stacked lanes, each named over its own trace.
      expect(find.text('Speed'), findsOneWidget);
      expect(find.text('Lateral G'), findsOneWidget);
      expect(find.text('Longitudinal G'), findsOneWidget);
      // Nothing plays until asked: a drive is not one lap.
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.play,
        ),
        findsOneWidget,
      );
    });

    testWidgets('the route follows the car, and a drag lets go', (
      WidgetTester tester,
    ) async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setBool(PlaybackViewController.followingKey, value: false);
      await tester.pumpWidget(host(driveColumnsJson(), prefs: prefs));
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

      final Finder play = find.byWidgetPredicate(
        (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.play,
      );
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(painter().carFraction, greaterThan(0.3));
      expect((car() - centre).distance, lessThan(1));

      final double zoomed = span();
      await tester.drag(find.byType(RlMap), const Offset(0, 100));
      await tester.pump();
      expect(
        tester
            .widget<PlaybackFollowToggle>(find.byType(PlaybackFollowToggle))
            .following,
        isFalse,
      );
      expect(span(), closeTo(zoomed, 0.5));
    });

    testWidgets('is on the roads, even where laps are replayed without a map', (
      WidgetTester tester,
    ) async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setBool(PlaybackViewController.onMapKey, value: false);
      await tester.pumpWidget(host(driveColumnsJson(), prefs: prefs));
      await tester.pumpAndSettle();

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

    testWidgets('the graph opens on a minute, pans, and zooms on tap', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(driveColumnsJson()));
      await tester.pumpAndSettle();
      final Finder lanes = find.byType(PlaybackLanes);
      double seconds() =>
          tester.widget<RlScrubber>(find.byType(RlScrubber)).progress * 600;
      final double width = tester.getSize(lanes).width;
      final Offset plot =
          tester.getRect(lanes).bottomLeft - const Offset(0, 16);

      expect(find.text('60s'), findsOneWidget);
      await tester.tapAt(plot + Offset(width / 2, 0));
      await tester.pumpAndSettle();
      expect(seconds(), closeTo(30, 0.5));

      // The trace follows the finger, so pulling it left moves time on.
      await tester.dragFrom(
        plot + Offset(width * 0.75, 0),
        Offset(-width / 2, 0),
      );
      await tester.pumpAndSettle();
      expect(seconds(), closeTo(60, 3));

      await tester.tap(find.text('60s'));
      await tester.pumpAndSettle();
      expect(find.text('30s'), findsOneWidget);
      await tester.tap(find.text('30s'));
      await tester.pumpAndSettle();
      expect(find.text('All'), findsOneWidget);
      await tester.tapAt(plot + Offset(width / 2, 0));
      await tester.pumpAndSettle();
      expect(seconds(), closeTo(300, 1));
    });

    testWidgets('the channel sheet offers only what the trace carries', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(driveColumnsJson()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();

      // The map tab: a drive has no lap timing to colour by, so it ends on Off.
      expect(find.text('Lap time'), findsNothing);
      expect(find.text('Off'), findsOneWidget);

      await tester.tap(find.text('Graph'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('Lateral G'), findsWidgets);
      // Channels the drive never recorded are simply absent, not apologised for.
      expect(find.text('Altitude'), findsNothing);
      expect(find.textContaining('Not recorded'), findsNothing);
    });

    testWidgets('engine channels from the summary are offered as graphs', (
      WidgetTester tester,
    ) async {
      store = FakeSessionStore(<StoredSession>[
        storedSession(
          id: sessionId,
          trackName: null,
          sessionType: SessionType.freeDrive,
          summary: const StoredSessionSummary(
            traceChannels: <String>[
              'speed',
              'lat_g',
              'long_g',
              'obd:Engine RPM',
            ],
          ),
        ),
      ]);
      await tester.pumpWidget(host(driveColumnsJson()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graph'));
      await tester.pumpAndSettle();

      expect(find.text('Speed, Engine RPM'), findsOneWidget);
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('Engine RPM'), findsOneWidget);
      await tester.ensureVisible(find.text('Engine RPM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Engine RPM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Its lane draws, reading a dash where the engine had no value yet.
      expect(find.text('Engine RPM'), findsOneWidget);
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

Matcher closeTo0001(double v) => closeTo(v, 0.0001);
