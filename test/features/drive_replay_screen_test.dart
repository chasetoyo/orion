import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/drive_trace.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_view_controller.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_route_mark.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_controls.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_map.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('driveTraceFrom', () {
    test('maps each server channel to its playback id, nulls kept', () {
      final DriveTrace trace = driveTraceFrom(
        ApiMultiTrace.fromJson(driveMultiTraceJson()),
      );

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
    });

    test('an empty trace has nothing to replay', () {
      final DriveTrace trace = driveTraceFrom(
        ApiMultiTrace.fromJson(<String, Object?>{
          'session_id': sessionId,
          'channels': <Object?>[],
          'points': <Object?>[],
        }),
      );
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

  group('DriveReplayScreen', () {
    late FakeSessionStore store;

    setUp(() {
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
              routes: <String, Object?>{'/analysis/trace': trace},
            ),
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
      await tester.pumpWidget(host(driveMultiTraceJson(), prefs: prefs));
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

    testWidgets('the plain route follows the car, and a drag lets go', (
      WidgetTester tester,
    ) async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setBool(PlaybackViewController.onMapKey, value: false);
      await prefs.setBool(PlaybackViewController.followingKey, value: false);
      await tester.pumpWidget(host(driveMultiTraceJson(), prefs: prefs));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);

      DriveRoutePainter painter() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((CustomPaint c) => c.painter)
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

    testWidgets('the channel sheet offers only what the trace carries', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(driveMultiTraceJson()));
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
      await tester.pumpWidget(host(driveMultiTraceJson()));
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
          'channel': 'speed',
          'min': 0.0,
          'max': 0.0,
          'points': <Object?>[],
        }),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RlEmptyState), findsOneWidget);
      expect(find.text('Nothing to replay'), findsOneWidget);
    });
  });
}

Matcher closeTo0001(double v) => closeTo(v, 0.0001);
