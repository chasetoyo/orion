import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/saved_session_data.dart';
import 'package:orion/features/sessions/application/session_insights_providers.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/api/sessions_api.dart';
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
  final DateTime scored = DateTime.utc(2026, 9, 20, 14, 30);

  /// The change feed delivering the session, analysed at [computedAt].
  Future<void> analysed(DateTime computedAt) => store.applyChanges(<ApiSession>[
    ApiSession.fromJson(
      sessionJson(summary: summaryBriefJson(computedAt: computedAt)),
    ),
  ], const <String>[]);

  Map<String, Object?> routes({double peakG = 1.1}) => <String, Object?>{
    '/laps': <Object?>[lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)],
    '/samples': telemetryColumnsJson(<ApiTelemetrySample>[
      ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
      ),
    ]),
    '/analysis/gg': <String, Object?>{
      'session_id': sessionId,
      'aligned': true,
      'peak_g': peakG,
    },
    '/segments': segmentsJson(),
    '/opportunities': emptyOpportunitiesJson(),
    '/corners': sessionCornersJson(),
  };

  ScriptedHttpService serving(Map<String, Object?> routes) =>
      ScriptedHttpService(<Object?>[], routes: routes);

  ScriptedHttpService offline() => serving(<String, Object?>{
    for (final String path in routes().keys) path: const NetworkFailure(),
  });

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    addTearDown(database.close);
  });

  SavedSessionData dataOver(ScriptedHttpService http) =>
      SavedSessionData(store, SessionsApi(http));

  test(
    'opening a session saves every screen, which then need no signal',
    () async {
      await analysed(scored);
      final ScriptedHttpService online = serving(routes());
      await dataOver(online).download(sessionId);
      expect(online.paths, hasLength(6));

      final ScriptedHttpService none = offline();
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          httpServiceProvider.overrideWithValue(none),
          sessionStoreProvider.overrideWithValue(store),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
      );
      addTearDown(container.dispose);

      expect(
        await container.read(sessionLapsProvider(sessionId).future),
        hasLength(1),
      );
      expect(
        await container.read(
          sessionLapSamplesProvider((
            sessionId: sessionId,
            lapNumber: 1,
          )).future,
        ),
        hasLength(1),
      );
      expect(
        (await container.read(sessionGgProvider(sessionId).future)).peakG,
        1.1,
      );
      expect(
        (await container.read(
          sessionSegmentsProvider(sessionId).future,
        )).segments,
        isNotEmpty,
      );
      await container.read(sessionOpportunitiesProvider(sessionId).future);
      await container.read(sessionCornersProvider(sessionId).future);
      expect(none.paths, isEmpty);
    },
  );

  test('opening it again asks for nothing', () async {
    await analysed(scored);
    await dataOver(serving(routes())).download(sessionId);

    final ScriptedHttpService http = serving(routes());
    await dataOver(http).download(sessionId);
    expect(http.paths, isEmpty);
  });

  test(
    'a lost signal keeps what arrived, and the rest comes next time',
    () async {
      await analysed(scored);
      await dataOver(
        serving(routes()..['/segments'] = const NetworkFailure()),
      ).download(sessionId);

      final ScriptedHttpService http = serving(routes());
      await dataOver(http).download(sessionId);
      expect(http.paths, <String>['/api/v1/sessions/$sessionId/segments']);
    },
  );

  test(
    'a re-analysed session shows its saved copy, then the new one',
    () async {
      await analysed(scored);
      await dataOver(serving(routes())).download(sessionId);
      await analysed(scored.add(const Duration(minutes: 5)));

      Future<List<double>> peaks(ScriptedHttpService http) => dataOver(
        http,
      ).watch(sessionId, ggPiece).map((ApiSessionGg gg) => gg.peakG).toList();

      expect(await peaks(offline()), <double>[1.1], reason: 'offline keeps it');
      expect(await peaks(serving(routes(peakG: 1.3))), <double>[1.1, 1.3]);
      expect(await peaks(offline()), <double>[1.3], reason: 'now current');
    },
  );

  test('nothing saved and no signal is a failure', () async {
    await analysed(scored);
    await expectLater(
      dataOver(offline()).watch(sessionId, ggPiece),
      emitsError(isA<NetworkFailure>()),
    );
  });

  test('a screen and the download share one request', () async {
    await analysed(scored);
    final ScriptedHttpService http = serving(routes())
      ..gate = Completer<void>();
    final SavedSessionData data = dataOver(http);
    final Future<void> download = data.download(sessionId);
    final Future<List<StoredLap>> laps = data.watch(sessionId, lapsPiece).first;
    await pumpEventQueue();
    http.gate!.complete();

    expect(await laps, hasLength(1));
    await download;
    expect(http.paths.where((String p) => p.endsWith('/laps')), hasLength(1));
  });

  test('a session deleted while downloading is not saved again', () async {
    await analysed(scored);
    final ScriptedHttpService http = serving(routes())
      ..gate = Completer<void>();
    final Future<void> download = dataOver(http).download(sessionId);
    await pumpEventQueue();
    await store.deleteSession(sessionId);
    http.gate!.complete();
    await download;

    expect(await store.savedKeys(sessionId), isEmpty);
  });

  test('a comparison with the all-time best is always asked again', () async {
    await analysed(scored);
    final SavedPiece<ApiSessionDelta> piece = deltaPiece(
      reference: DeltaSource.personalBest,
    );
    final ScriptedHttpService http = serving(<String, Object?>{
      '/delta': deltaJson(),
    });
    expect(await dataOver(http).watch(sessionId, piece).length, 1);
    expect(await dataOver(http).watch(sessionId, piece).length, 2);
    expect(http.paths, hasLength(2));
  });

  test('a server that refused is not asked again straight away', () async {
    await analysed(scored);
    final ScriptedHttpService http = serving(<String, Object?>{
      '/laps': const ServerFailure(statusCode: 429),
    });
    final SavedSessionData data = dataOver(http);
    Future<void> ask() => expectLater(
      data.watch(sessionId, lapsPiece),
      emitsError(isA<ServerFailure>()),
    );

    await ask();
    await ask();
    expect(http.paths, hasLength(1));

    data.forgetFailures(sessionId);
    await ask();
    expect(http.paths, hasLength(2));
  });
}
