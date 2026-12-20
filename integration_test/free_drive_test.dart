import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/http/http_service.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_scrubber.dart';

import '../test/support/fake_session_store.dart';
import '../test/support/scripted_http_service.dart';
import '../test/support/session_fixtures.dart';

/// A free drive on a real simulator: the summary, its replay with three
/// stacked lanes, playback and scrubbing, and the channel sheet. Screenshots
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
      expect(find.text('29:06'), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_1_summary');

      await tester.tap(find.text('Replay drive'));
      await tester.pumpAndSettle();
      expect(find.byType(DriveReplayScreen), findsOneWidget);

      // Scrub a third of the way in, then let it play for a moment.
      final Rect track = tester.getRect(find.byType(RlScrubber));
      await tester.dragFrom(
        track.centerLeft + const Offset(2, 0),
        Offset(track.width * 0.38, 0),
      );
      await tester.pumpAndSettle();
      await binding.takeScreenshot('free_drive_${theme}_2_replay');

      await tester.tap(
        find.byWidgetPredicate(
          (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.play,
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(
        find.byWidgetPredicate(
          (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.pause,
        ),
      );
      await tester.pumpAndSettle();
      await binding.takeScreenshot('free_drive_${theme}_3_played');

      await tester.tap(
        find.byWidgetPredicate(
          (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.sliders,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('COLOUR THE MAP BY'), findsOneWidget);
      // The map painted by lateral G instead of speed.
      await tester.tap(find.text('Lateral G').last);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('free_drive_${theme}_4_display_map');

      await tester.tap(find.text('Graph'));
      await tester.pumpAndSettle();
      expect(find.text('3 of 3'), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_5_display_graph');

      // Speed dragged from the top to the bottom by its handle.
      final TestGesture drag = await tester.startGesture(
        tester.getCenter(
          find
              .byWidgetPredicate(
                (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.grip,
              )
              .first,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (int i = 0; i < 12; i++) {
        await drag.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();

      // Then longitudinal G hidden by its box.
      await tester.tap(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Longitudinal G').last,
                matching: find.byType(Row),
              )
              .first,
          matching: find.byWidgetPredicate(
            (Widget w) => w is RlGlyph && w.glyph == RlGlyphs.check,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.text('MORE GRAPHS'), findsOneWidget);

      // And an engine channel from the summary's list added at the bottom.
      await tester.tap(find.text('Engine RPM'));
      await tester.pumpAndSettle();
      expect(find.text('3 of 3'), findsOneWidget);
      await binding.takeScreenshot('free_drive_${theme}_6_reordered');

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Longitudinal G'), findsNothing);
      expect(find.text('Engine RPM'), findsOneWidget);
      // The lanes follow the new order: lateral G on top, speed under it.
      expect(
        tester.getTopLeft(find.text('Lateral G').first).dy,
        lessThan(tester.getTopLeft(find.text('Speed').last).dy),
      );
      await binding.takeScreenshot('free_drive_${theme}_7_lanes');
    });
  }
}

/// Serves one drive's trace per channel, so each lane draws its own shape.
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
            'lat':
                39.10 -
                0.05 *
                    (0.35 * math.sin(i / _n * 4.2 + 0.5) +
                        0.08 * math.cos(i / _n * 13)),
            'lng': -77.95 + 0.12 * (i / _n + 0.06 * math.sin(i / _n * 9)),
            'elapsed_s': i / _n * _total,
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
    double value(double t) => switch (channel) {
      'lat_g' =>
        (0.45 * math.sin(t * 37) * math.sin(t * 5 + 0.4) +
                0.08 * math.sin(t * 90))
            .abs(),
      'long_g' => 0.3 * math.cos(t * 11) + 0.12 * math.cos(t * 29 + 1),
      _ => _speed(t),
    };
    return <String, Object?>{
      'session_id': sessionId,
      'channel': channel,
      'points': <Map<String, Object?>>[
        for (int i = 0; i <= _n; i++)
          <String, Object?>{
            'lat':
                39.10 -
                0.05 *
                    (0.35 * math.sin(i / _n * 4.2 + 0.5) +
                        0.08 * math.cos(i / _n * 13)),
            'lng': -77.95 + 0.12 * (i / _n + 0.06 * math.sin(i / _n * 9)),
            'elapsed_s': i / _n * _total,
            'value': value(i / _n),
          },
      ],
    };
  }
}
