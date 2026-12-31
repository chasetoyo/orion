import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/lap_trace_providers.dart';
import 'package:orion/features/sessions/application/saved_session_data.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/driven_laps.dart';
import '../support/fake_track_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// While Perseus analyses a session, every saved answer about it counts as out
/// of date and is asked for again. These check that it is asked for once.
void main() {
  final Circuit circuit = Circuit();
  const List<int> laps = <int>[3, 4, 6, 7];

  Future<(ProviderContainer, ScriptedHttpService)> analysing() async {
    final AppDatabase database = AppDatabase.memory();
    addTearDown(database.close);
    final DriftSessionStore store = DriftSessionStore(database);
    await store.applyChanges(<ApiSession>[
      ApiSession.fromJson(
        sessionJson(
          trackConfigId: 'circuit',
          summaryStatus: 'processing',
          summary: summaryBriefJson(computedAt: DateTime.utc(2026, 9, 20)),
        ),
      ),
    ], const <String>[]);
    final ScriptedHttpService http = ScriptedHttpService(
      <Object?>[],
      routes: <String, Object?>{
        '/laps': <Object?>[
          for (final int lap in laps)
            lapJson(
              lapNumber: lap,
              id: 'lap-$lap',
              quality: 'clean',
              durationMs: circuit.durationMs(const <int, double>{}),
            ),
        ],
        '/samples': telemetryColumnsJson(<ApiTelemetrySample>[
          for (final int lap in laps)
            for (final StoredSample s in circuit.lap(lap, startS: lap * 100))
              ApiTelemetrySample.fromJson(
                sampleJson(
                  elapsedS: s.elapsedS,
                  lat: s.lat,
                  lng: s.lng,
                  lapNumber: lap,
                ),
              ),
        ]),
        '/analysis/gg': <String, Object?>{'session_id': sessionId},
        '/segments': segmentsJson(),
        '/opportunities': emptyOpportunitiesJson(),
        '/corners': sessionCornersJson(),
      },
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(store),
        trackStoreProvider.overrideWithValue(
          FakeTrackStore(<StoredTrack>[
            storedTrack(
              id: 'track',
              name: 'Circuit',
              configs: <StoredTrackConfig>[circuit.config()],
            ),
          ]),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);
    // What opening the session does. Only an answer already saved is shown
    // first and then replaced, which is what started the requests over.
    await container.read(savedSessionDataProvider).download(sessionId);
    http.paths.clear();
    return (container, http);
  }

  Future<void> expectAskedOnce(
    ProviderListenable<AsyncValue<Object?>> card,
    String endpoint,
  ) async {
    final (ProviderContainer container, ScriptedHttpService http) =
        await analysing();
    container.listen<AsyncValue<Object?>>(card, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(container.read(card).valueOrNull, isNotNull);
    expect(http.paths.where((String p) => p.endsWith(endpoint)), hasLength(1));
    expect(http.paths.toSet(), hasLength(http.paths.length));
  }

  test('time lost asks for each answer once', () async {
    await expectAskedOnce(sessionTimeLostProvider(sessionId), '/segments');
  });

  test('turns asks for each answer once', () async {
    await expectAskedOnce(sessionTurnsProvider(sessionId), '/corners');
  });
}
