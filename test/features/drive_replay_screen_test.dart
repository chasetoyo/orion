import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/drive_trace.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_glyph.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('driveTraceFrom', () {
    test('puts the G traces on the speed trace clock', () {
      final DriveTrace trace = driveTraceFrom(
        speed: ApiSessionTrace.fromJson(driveTraceJson()),
        // Sampled at different times from speed, as a per-channel downsample
        // returns it.
        latG: ApiSessionTrace.fromJson(<String, Object?>{
          'session_id': sessionId,
          'channel': 'lat_g',
          'min': 0.0,
          'max': 0.6,
          'points': <Map<String, Object?>>[
            <String, Object?>{
              'lat': 0.0,
              'lng': 0.0,
              'elapsed_s': 0.0,
              'value': 0.0,
            },
            <String, Object?>{
              'lat': 0.0,
              'lng': 0.0,
              'elapsed_s': 600.0,
              'value': 0.6,
            },
          ],
        }),
      );

      expect(trace.elapsedS, <double>[0, 60, 120, 600]);
      expect(trace.values[PlaybackChannel.speedId], <double>[0, 40, 74, 30]);
      expect(
        trace.values[PlaybackChannel.lateralGId],
        <double>[0, 0.06, 0.12, 0.6].map(closeTo0001).toList(),
      );
      // Longitudinal G failed: left out, never plotted as zero.
      expect(trace.channels.map((PlaybackChannel c) => c.id), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
      ]);
    });

    test('an empty speed trace has nothing to replay', () {
      final DriveTrace trace = driveTraceFrom(
        speed: ApiSessionTrace.fromJson(<String, Object?>{
          'session_id': sessionId,
          'channel': 'speed',
          'min': 0.0,
          'max': 0.0,
          'points': <Object?>[],
        }),
      );
      expect(trace.positions, isEmpty);
      expect(trace.channels, isEmpty);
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
      await tester.pumpWidget(host(driveTraceJson(), prefs: prefs));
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

    testWidgets('the channel sheet offers only what the trace carries', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(driveTraceJson()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Channels'));
      await tester.pumpAndSettle();

      expect(find.text('Lateral G'), findsWidgets);
      // Altitude is not on the trace, so it is listed but dimmed; a lap's
      // mini-sector choice and
      // adapter note have no meaning on a drive with no laps.
      expect(
        find.ancestor(
          of: find.text('Altitude'),
          matching: find.byType(Opacity),
        ),
        findsOneWidget,
      );
      expect(find.text('Lap time'), findsNothing);
      expect(find.text('None'), findsOneWidget);
      expect(find.textContaining('OBD-II'), findsNothing);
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
