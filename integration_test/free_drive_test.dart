import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_drive_view.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_lanes.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_line_view.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/http/http_service.dart';
import 'package:orion/widgets/rl_scrubber.dart';

import '../test/support/fake_session_store.dart';
import '../test/support/scripted_http_service.dart';
import '../test/support/session_fixtures.dart';

/// A free drive on a real simulator: the summary, then its replay on the road,
/// on the map and as graphs. Screenshots
/// land in `build/screenshots/free_drive_*` when run through `flutter drive`.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final bool dark in <bool>[true, false]) {
    final String theme = dark ? 'dark' : 'light';

    testWidgets('free drive summary and replay, $theme', (
      WidgetTester tester,
    ) async {
      final FakeSessionStore store = FakeSessionStore(<StoredSession>[
        storedSession(
          id: sessionId,
          trackName: null,
          configName: null,
          sessionType: SessionType.freeDrive,
          startedAt: DateTime(2026, 12, 19, 10, 41, 12),
          endedAt: DateTime(2026, 12, 19, 11, 10, 18),
        ),
      ]);
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(<String, Object?>{
          ...freeDriveSummaryJson(),
          'trace_channels': <String>[
            'speed',
            'lat_g',
            'long_g',
            'altitude',
            'obd:Engine RPM',
            'obd:Throttle Position (%)',
          ],
        }),
      );
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString('playback.channels', '["speed","accelY","accelX"]');
      await prefs.setString('playback.mapChannel', 'speed');

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sessionStoreProvider.overrideWithValue(store),
            keyValueStoreProvider.overrideWithValue(prefs),
            httpServiceProvider.overrideWithValue(_DriveHttp()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            home: const SessionSummaryScreen(sessionId: sessionId),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (dark) await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();

      expect(find.text('Free drive'), findsOneWidget);
      expect(find.text('29 min', findRichText: true), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_1_summary');

      await tester.tap(find.byType(RoadMap));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(DriveReplayScreen), findsOneWidget);

      // It plays from the start, as a lap does, so it is paused to look at.
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      final Rect track = tester.getRect(find.byType(RlScrubber));
      await tester.dragFrom(
        track.centerLeft + const Offset(2, 0),
        Offset(track.width * 0.38, 0),
      );
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(PlaybackDriveView), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_2_drive');

      await tester.tap(find.text('Map'));
      await tester.pumpAndSettle();
      expect(find.byType(PlaybackLineView), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_3_map');

      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      expect(find.text('COLOUR THE MAP BY'), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_4_display');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Graphs'));
      await tester.pumpAndSettle();
      Finder lane(String label) => find.descendant(
        of: find.byType(PlaybackLanes),
        matching: find.text(label),
      );
      expect(lane('Long G'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Display'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shifting'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('free_drive_${theme}_5_graph_choices');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(lane('Long G'), findsNothing);
      expect(lane('RPM'), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_6_graphs');
    });
  }
}

/// Serves one drive: its route for the summary, and its samples to replay.
class _DriveHttp extends ScriptedHttpService {
  _DriveHttp() : super(const <Object?>[]);

  static const int _n = 400;
  static const double _total = 1746.5;

  @override
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) async {
    if (path.endsWith('/samples')) {
      List<double?> all(String id) => <double?>[
        for (int i = 0; i <= _n; i++) _value(id, i / _n),
      ];
      return Ok<T>(
        decode(<String, Object?>{
          'session_id': sessionId,
          'lap_number': List<int?>.filled(_n + 1, null),
          'gps_update': List<bool>.filled(_n + 1, true),
          for (final String key in <String>['elapsed_s', 'lat', 'lng'])
            key: <Object?>[for (int i = 0; i <= _n; i++) _at(i)[key]],
          'speed_mph': all('speed'),
          'accel_x': all('long_g'),
          'accel_y': all('lat_g'),
          'obd': <String, Object?>{
            'Engine RPM': all('obd:Engine RPM'),
            'Throttle Position (%)': all('obd:Throttle Position (%)'),
          },
        }),
      );
    }
    if (!path.endsWith('/analysis/trace')) {
      return super.get<T>(path, decode: decode, query: query);
    }
    if (query?['channels'] case final String channels) {
      return Ok<T>(decode(_multi(channels.split(','))));
    }
    final String channel = query?['channel'] as String? ?? 'speed';
    return Ok<T>(decode(_trace(channel)));
  }

  static double? _value(String channel, double t) => switch (channel) {
    'lat_g' =>
      (0.45 * math.sin(t * 37) * math.sin(t * 5 + 0.4) +
              0.08 * math.sin(t * 90))
          .abs(),
    'long_g' => 0.3 * math.cos(t * 11) + 0.12 * math.cos(t * 29 + 1),
    'altitude' => 120 + 40 * math.sin(t * 3) + 6 * math.sin(t * 17),
    // The adapter connected a little after the drive began.
    'obd:Engine RPM' => t < 0.06 ? null : 900 + _speed(t) * 55,
    'obd:Throttle Position (%)' =>
      t < 0.06 ? null : (20 + 60 * math.sin(t * 23).abs()),
    _ => _speed(t),
  };

  static Map<String, Object?> _multi(List<String> channels) {
    return <String, Object?>{
      'session_id': sessionId,
      'channels': <Map<String, Object?>>[
        for (final String id in channels)
          <String, Object?>{'id': id, 'unit': ''},
      ],
      'points': <Map<String, Object?>>[
        for (int i = 0; i <= _n; i++)
          <String, Object?>{
            ..._at(i),
            'values': <double?>[
              for (final String id in channels) _value(id, i / _n),
            ],
          },
      ],
    };
  }

  static double _speed(double t) {
    double s = 56 + 14 * math.sin(t * 11) + 7 * math.sin(t * 29 + 1);
    for (final (double at, double width) in <(double, double)>[
      (0, 0.03),
      (0.31, 0.015),
      (0.62, 0.018),
      (1, 0.03),
    ]) {
      s *= 1 - math.exp(-math.pow((t - at) / width, 2));
    }
    return s.clamp(0, 74);
  }

  static Map<String, Object?> _trace(String channel) {
    return <String, Object?>{
      'session_id': sessionId,
      'channel': channel,
      'points': <Map<String, Object?>>[
        for (int i = 0; i <= _n; i++)
          <String, Object?>{..._at(i), 'value': _value(channel, i / _n) ?? 0},
      ],
    };
  }

  /// Where the car is at point [i], shared by both response shapes.
  static Map<String, Object?> _at(int i) => <String, Object?>{
    'lat':
        39.10 -
        0.05 *
            (0.35 * math.sin(i / _n * 4.2 + 0.5) +
                0.08 * math.cos(i / _n * 13)),
    'lng': -77.95 + 0.12 * (i / _n + 0.06 * math.sin(i / _n * 9)),
    'elapsed_s': i / _n * _total,
  };
}
