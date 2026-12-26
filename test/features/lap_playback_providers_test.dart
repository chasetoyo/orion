import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/lap_analysis.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/saved_session_seeds.dart';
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

  group('sessionLapSamplesProvider', () {
    test('reads from the local cache without a request', () async {
      await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
      ]);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerFor(http);

      final List<StoredSample> samples = await container.read(
        sessionLapSamplesProvider((sessionId: sessionId, lapNumber: 1)).future,
      );

      expect(samples, hasLength(1));
      expect(http.paths, isEmpty);
    });

    test('one request brings the whole session, and is saved', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        telemetryColumnsJson(<ApiTelemetrySample>[
          for (final int lap in <int>[1, 1, 2])
            ApiTelemetrySample.fromJson(
              sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: lap),
            ),
        ]),
      ]);
      final ProviderContainer container = containerFor(http);

      Future<List<StoredSample>> lap(int number) => container.read(
        sessionLapSamplesProvider((
          sessionId: sessionId,
          lapNumber: number,
        )).future,
      );
      expect(await lap(1), hasLength(2));
      expect(await lap(2), hasLength(1));

      expect(http.paths, <String>['/api/v1/sessions/$sessionId/samples']);
      expect(http.queries.single, <String, Object?>{
        'format': 'columns',
        'hz': 10,
      });
    });
  });

  group('lapPlaybackAnalysisProvider', () {
    test(
      'is all-neutral on a lap played back with nothing else cached',
      () async {
        await store.seedLaps(sessionId, <ApiLap>[
          ApiLap.fromJson(
            lapJson(lapNumber: 1, id: 'lap-1', durationMs: 20000),
          ),
        ]);
        await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
          for (int i = 0; i <= 20; i++)
            ApiTelemetrySample.fromJson(
              sampleJson(
                elapsedS: i.toDouble(),
                lat: 0,
                lng: i * 0.0001,
                lapNumber: 1,
              ),
            ),
        ]);

        final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
        final ProviderContainer container = containerFor(http);

        final LapPlaybackAnalysis analysis = await container.read(
          lapPlaybackAnalysisProvider((
            sessionId: sessionId,
            lapNumber: 1,
          )).future,
        );

        expect(analysis.tones, hasLength(LapAnalysis.miniSectorDivisions));
        expect(
          analysis.tones.every(
            (MiniSectorTone t) => t == MiniSectorTone.neutral,
          ),
          isTrue,
        );
        expect(
          analysis.boundaryTimes,
          hasLength(LapAnalysis.miniSectorDivisions + 1),
        );
        // Never touches the network for any lap other than the one requested.
        expect(http.paths, isEmpty);
      },
    );

    test(
      'compares against another lap once its samples are cached too',
      () async {
        await store.seedLaps(sessionId, <ApiLap>[
          ApiLap.fromJson(
            lapJson(lapNumber: 1, id: 'lap-1', durationMs: 20000),
          ),
          ApiLap.fromJson(
            lapJson(lapNumber: 2, id: 'lap-2', durationMs: 20000),
          ),
        ]);
        for (final int lap in <int>[1, 2]) {
          await store.seedSamples(sessionId, lap, <ApiTelemetrySample>[
            for (int i = 0; i <= 20; i++)
              ApiTelemetrySample.fromJson(
                sampleJson(
                  elapsedS: i.toDouble(),
                  lat: 0,
                  lng: i * 0.0001,
                  lapNumber: lap,
                ),
              ),
          ]);
        }

        final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
        final ProviderContainer container = containerFor(http);

        final LapPlaybackAnalysis analysis = await container.read(
          lapPlaybackAnalysisProvider((
            sessionId: sessionId,
            lapNumber: 1,
          )).future,
        );

        // Identical laps: every mini-sector is a tie, which reads as best
        // (this lap matches the fastest recorded, including itself).
        expect(
          analysis.tones.every((MiniSectorTone t) => t == MiniSectorTone.best),
          isTrue,
        );
        expect(http.paths, isEmpty);
      },
    );

    test(
      'excludes the out-lap and unclosed laps from the comparison set',
      () async {
        await store.seedLaps(sessionId, <ApiLap>[
          ApiLap.fromJson(lapJson(lapNumber: 0, id: 'out', durationMs: 5000)),
          ApiLap.fromJson(
            lapJson(lapNumber: 1, id: 'lap-1', durationMs: 20000),
          ),
          ApiLap.fromJson(lapJson(lapNumber: 2, id: 'unclosed')), // no duration
        ]);
        await store.seedSamples(sessionId, 1, <ApiTelemetrySample>[
          for (int i = 0; i <= 20; i++)
            ApiTelemetrySample.fromJson(
              sampleJson(
                elapsedS: i.toDouble(),
                lat: 0,
                lng: i * 0.0001,
                lapNumber: 1,
              ),
            ),
        ]);
        // The out-lap and the unclosed lap both have cached samples, but
        // neither should count as a comparison reference.
        await store.seedSamples(sessionId, 0, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 0, lat: 0, lng: 0, lapNumber: 0),
          ),
        ]);
        await store.seedSamples(sessionId, 2, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 0, lat: 0, lng: 0, lapNumber: 2),
          ),
        ]);

        final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
        final ProviderContainer container = containerFor(http);

        final LapPlaybackAnalysis analysis = await container.read(
          lapPlaybackAnalysisProvider((
            sessionId: sessionId,
            lapNumber: 1,
          )).future,
        );

        // No valid other lap to compare against, so still neutral throughout.
        expect(
          analysis.tones.every(
            (MiniSectorTone t) => t == MiniSectorTone.neutral,
          ),
          isTrue,
        );
      },
    );
  });
}
