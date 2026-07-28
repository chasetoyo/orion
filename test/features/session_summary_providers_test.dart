import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late AppDatabase database;
  late SessionStore store;

  ProviderContainer containerFor(ScriptedHttpService http) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    addTearDown(database.close);
  });

  group('sessionSummaryFetchProvider', () {
    test('makes no request when a summary is already cached', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);
      await store.upsertSummary(sessionId, summary());

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      await container.read(sessionSummaryFetchProvider(sessionId).future);

      expect(http.paths, isEmpty);
    });

    test('fetches on a genuine cache miss', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        summaryJson(),
      ]);
      final ProviderContainer container = containerFor(http);

      await container.read(sessionSummaryFetchProvider(sessionId).future);

      expect(http.paths, <String>['/api/v1/sessions/$sessionId/summary']);
      expect((await store.sessionById(sessionId))!.hasSummary, isTrue);
    });

    test(
      'a still-computing response leaves the store untouched, no throw',
      () async {
        await store.upsertSessions(<ApiSession>[
          ApiSession.fromJson(sessionJson()),
        ]);

        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          summaryComputingJson,
        ]);
        final ProviderContainer container = containerFor(http);

        await container.read(sessionSummaryFetchProvider(sessionId).future);

        expect((await store.sessionById(sessionId))!.hasSummary, isFalse);
      },
    );
  });

  group('sessionLapsProvider', () {
    test('reads from the local cache without a request', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
      ]);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      final List<dynamic> laps = await container.read(
        sessionLapsProvider(sessionId).future,
      );

      expect(laps, hasLength(1));
      expect(http.paths, isEmpty);
    });

    test('fetches and caches on a miss', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <Object?>[
          lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000),
          lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412),
        ],
      ]);
      final ProviderContainer container = containerFor(http);

      final List<dynamic> laps = await container.read(
        sessionLapsProvider(sessionId).future,
      );

      expect(laps, hasLength(2));
      expect(http.paths, <String>['/api/v1/sessions/$sessionId/laps']);
      expect(await store.lapsFor(sessionId), hasLength(2));
    });
  });

  group('sessionOptimalLapProvider', () {
    test('is null with fewer than two laps holding cached samples', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000)),
      ]);
      // Only one lap ever had its samples cached (e.g. from a playback visit).
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 88.412, lat: 39.24, lng: -77.96, lapNumber: 1),
        ),
      ]);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      final LapTime? optimal = await container.read(
        sessionOptimalLapProvider(sessionId).future,
      );

      expect(optimal, isNull);
      // Reading it never hits the network — samples only ever arrive via
      // playback, not this provider.
      expect(http.paths, isEmpty);
    });

    test('computes once two laps have cached samples', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000)),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000)),
      ]);
      for (final int lap in <int>[1, 2]) {
        await store.upsertSamples(sessionId, lap, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: lap),
          ),
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 90, lat: 39.24, lng: -77.96, lapNumber: lap),
          ),
        ]);
      }

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      final LapTime? optimal = await container.read(
        sessionOptimalLapProvider(sessionId).future,
      );

      expect(optimal, isNotNull);
    });

    test('skips the out-lap and unclosed laps', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'out', durationMs: 40000)),
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'unclosed')), // no duration
      ]);
      await store.upsertSamples(sessionId, 0, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 0),
        ),
      ]);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      final LapTime? optimal = await container.read(
        sessionOptimalLapProvider(sessionId).future,
      );

      expect(optimal, isNull);
    });
  });
}
