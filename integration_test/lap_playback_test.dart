import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_lanes.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_glyph.dart';

import '../test/support/fake_session_store.dart';
import '../test/support/saved_session_seeds.dart';
import '../test/support/scripted_http_service.dart';
import '../test/support/session_fixtures.dart';

/// One lap on a real simulator: the map with its graph lanes under it, and a
/// lane dragged by its grip. Screenshots land in `build/screenshots/lap_*`
/// when run through `flutter drive`.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final bool dark in <bool>[true, false]) {
    final String theme = dark ? 'dark' : 'light';

    testWidgets('lap playback with graph lanes, $theme', (
      WidgetTester tester,
    ) async {
      final FakeSessionStore store = FakeSessionStore(<StoredSession>[
        storedSession(id: sessionId),
      ]);
      await store.seedLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 8000)),
      ]);
      await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
        for (int i = 0; i <= 80; i++)
          ApiTelemetrySample.fromJson(
            sampleJson(
              elapsedS: i / 10,
              lat: 39.23 + 0.01 * math.sin(i / 80 * 2 * math.pi),
              lng: -77.97 + 0.006 * math.sin(i / 80 * 4 * math.pi),
              lapNumber: 1,
              speedMph: 60 + 25 * math.sin(i / 7),
              accelY: 0.6 * math.sin(i / 9),
              accelX: 0.4 * math.cos(i / 5),
              obd: <String, Object?>{
                'Engine RPM': 4000 + 2000 * math.sin(i / 7),
              },
            ),
          ),
      ]);
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString(
        'playback.channels',
        '["speed","accelY","Engine RPM"]',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sessionStoreProvider.overrideWithValue(store),
            httpServiceProvider.overrideWithValue(
              ScriptedHttpService(<Object?>[]),
            ),
            keyValueStoreProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            home: const LapPlaybackScreen(sessionId: sessionId, lapNumber: 1),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      if (dark) await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();

      expect(find.byType(PlaybackLanes), findsOneWidget);
      await binding.takeScreenshot('lap_${theme}_1_lanes');

      // Speed dragged under lateral G by its grip.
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
      await binding.takeScreenshot('lap_${theme}_2_dragging');
      for (int i = 0; i < 9; i++) {
        await drag.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();
      Finder lane(String label) => find.descendant(
        of: find.byType(PlaybackLanes),
        matching: find.text(label),
      );
      expect(
        tester.getTopLeft(lane('Lateral G')).dy,
        lessThan(tester.getTopLeft(lane('Speed')).dy),
      );
      await binding.takeScreenshot('lap_${theme}_3_reordered');
    });
  }
}
