import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/lap_timer/application/live_delta.dart';
import 'package:orion/features/lap_timer/application/personal_best.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// [lapJson] with an explicit session id — the fixture always embeds the
/// shared constant, which only one session in a multi-session test can be.
Map<String, Object?> lapJsonFor({
  required String sessionId,
  required int lapNumber,
  required String id,
  int? durationMs,
  DateTime? startedAt,
}) {
  return <String, Object?>{
    ...lapJson(
      lapNumber: lapNumber,
      id: id,
      durationMs: durationMs,
      startedAt: startedAt,
    ),
    'session_id': sessionId,
  };
}

/// A sample at [step]*≈11.1 m along the lap, [elapsedS] seconds into the
/// session — full double precision, unlike the `recorded_at` wall clock,
/// which drift's default column type only keeps to the nearest second.
Map<String, Object?> pointJson({required int step, required double elapsedS}) {
  return <String, Object?>{
    'id': 'sample-$step',
    'session_id': sessionId,
    'lap_number': 1,
    'elapsed_s': elapsedS,
    'gps_update': true,
    'gps_delay_s': 0.0,
    'accuracy_m': 3.0,
    'lat': 0.0,
    'lng': step * 0.0001,
    'altitude_m': 120.0,
    'speed_mph': 60.0,
    'heading': 90.0,
    'accel_x': 0.0,
    'accel_y': 0.0,
    'accel_z': 1.0,
    'obd_update': false,
    'recorded_at': DateTime.utc(2026, 7, 20, 14, 5).toIso8601String(),
  };
}

void main() {
  late AppDatabase database;
  late SessionStore store;

  ProviderContainer containerFor([List<Object?> script = const <Object?>[]]) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(List<Object?>.of(script)),
        ),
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

  test(
    'finds the fastest closed lap across every session on a config',
    () async {
      const String slowSessionId = 'session-slow';
      const String fastSessionId = 'session-fast';

      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson(id: slowSessionId)),
        ApiSession.fromJson(sessionJson(id: fastSessionId)),
      ]);
      await store.upsertLaps(slowSessionId, <ApiLap>[
        ApiLap.fromJson(
          lapJsonFor(sessionId: slowSessionId, lapNumber: 0, id: 'slow-out'),
        ),
        ApiLap.fromJson(
          lapJsonFor(
            sessionId: slowSessionId,
            lapNumber: 1,
            id: 'slow-1',
            durationMs: 90000,
          ),
        ),
      ]);
      await store.upsertLaps(fastSessionId, <ApiLap>[
        ApiLap.fromJson(
          lapJsonFor(sessionId: fastSessionId, lapNumber: 0, id: 'fast-out'),
        ),
        ApiLap.fromJson(
          lapJsonFor(
            sessionId: fastSessionId,
            lapNumber: 1,
            id: 'fast-1',
            durationMs: 80000,
          ),
        ),
      ]);

      final ProviderContainer container = containerFor();
      final LapKey? key = await container.read(
        personalBestLapLocationProvider(trackConfigId).future,
      );

      expect(key, (sessionId: fastSessionId, lapNumber: 1));
    },
  );

  test(
    'the out-lap and an unclosed lap are never the reference, however fast',
    () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);
      await store.upsertLaps(sessionId, <ApiLap>[
        // The out-lap has no duration at all in practice; giving it one here
        // still must not win — lap 0 is excluded by number, not by nullness.
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'out', durationMs: 1000)),
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'unclosed')),
        ApiLap.fromJson(lapJson(lapNumber: 2, id: 'closed', durationMs: 85000)),
      ]);

      final ProviderContainer container = containerFor();
      final LapKey? key = await container.read(
        personalBestLapLocationProvider(trackConfigId).future,
      );

      expect(key, (sessionId: sessionId, lapNumber: 2));
    },
  );

  test('null with no sessions on this configuration', () async {
    final ProviderContainer container = containerFor();
    final LapKey? key = await container.read(
      personalBestLapLocationProvider('nobody-has-driven-here').future,
    );
    expect(key, isNull);
  });

  test(
    'builds a LapTrace from elapsedS, anchored to the lap\'s first sample',
    () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 3100)),
      ]);
      // Session-relative elapsedS, exactly as the server sends it. The lap's
      // own first stored sample becomes the trace's zero — some way into the
      // session, never actually zero itself.
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(pointJson(step: 0, elapsedS: 40.1)),
        ApiTelemetrySample.fromJson(pointJson(step: 10, elapsedS: 41.1)),
        ApiTelemetrySample.fromJson(pointJson(step: 20, elapsedS: 42.1)),
      ]);

      final ProviderContainer container = containerFor();
      final LapTrace? trace = await container.read(
        personalBestReferenceProvider(trackConfigId).future,
      );

      expect(trace, isNotNull);
      expect(trace!.isUsable, isTrue);
      expect(trace.timeAtDistance(0), Duration.zero);
      expect(
        trace.timeAtDistance(trace.distanceMetres),
        const Duration(seconds: 2),
      );
      expect(trace.distanceMetres, closeTo(222.6, 1));
    },
  );

  test('null when nothing has samples cached for the best lap', () async {
    await store.upsertSessions(<ApiSession>[
      ApiSession.fromJson(sessionJson()),
    ]);
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 85000)),
    ]);

    // Nothing cached for the lap, so the samples provider falls back to a
    // fetch — which comes back genuinely empty, same as a lap Perseus never
    // received telemetry for.
    final ProviderContainer container = containerFor(<Object?>[
      const <String, Object?>{'samples': <Object?>[]},
    ]);
    final LapTrace? trace = await container.read(
      personalBestReferenceProvider(trackConfigId).future,
    );

    expect(trace, isNull);
  });
}
