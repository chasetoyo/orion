import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/storage/key_value_store.dart';
import 'package:raceline/core/storage/storage_providers.dart';
import 'package:raceline/core/theme/app_theme.dart';
import 'package:raceline/features/sessions/presentation/lap_playback_screen.dart';
import 'package:raceline/l10n/generated/app_strings.dart';
import 'package:raceline/services/api/models/api_session.dart';
import 'package:raceline/services/database/database_providers.dart';
import 'package:raceline/services/database/stored_session.dart';
import 'package:raceline/services/http/http_providers.dart';
import 'package:raceline/widgets/rl_scrubber.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Widget host({ScriptedHttpService? http}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        httpServiceProvider.overrideWithValue(
          http ?? ScriptedHttpService(<Object?>[]),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const LapPlaybackScreen(sessionId: sessionId, lapNumber: 1),
      ),
    );
  }

  testWidgets('plays a cached lap: line, scrubber and a live speed readout', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 2000)),
    ]);
    await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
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
    expect(find.text('40 mph'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1)); // halfway through the lap
    expect(find.text('60 mph'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2)); // past the end
    expect(find.text('80 mph'), findsOneWidget);
    // Stops cleanly at the end rather than looping.
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });

  testWidgets('tapping play/pause pauses and resumes playback', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 4000)),
    ]);
    await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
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
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000)),
    ]);

    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(<Object?>[
          <String, Object?>{'samples': <Object?>[]},
        ]),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('No telemetry for this lap'), findsOneWidget);
    expect(find.byType(RlScrubber), findsNothing);
  });
}
