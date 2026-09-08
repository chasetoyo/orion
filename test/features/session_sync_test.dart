import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/session_sync_controller.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/sessions_api.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// One page of `GET /api/v1/sessions`.
Map<String, Object?> _page(List<Map<String, Object?>> sessions) {
  return <String, Object?>{
    'sessions': sessions,
    'limit': SessionsApi.pageSize,
    'offset': 0,
    'total_count': sessions.length,
  };
}

/// A page that is exactly full, so the sync loop asks for another.
List<Map<String, Object?>> _fullPage() {
  return <Map<String, Object?>>[
    for (int i = 0; i < SessionsApi.pageSize; i++)
      sessionJson(
        id: 'generated-session-$i',
        trackConfigId: null,
        status: 'active',
      ),
  ];
}

void main() {
  late AppDatabase database;
  late SessionStore store;
  late InMemoryKeyValueStore prefs;

  ProviderContainer containerFor(ScriptedHttpService http) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(store),
        keyValueStoreProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> syncWith(ScriptedHttpService http, {DateTime? now}) {
    return containerFor(
      http,
    ).read(sessionSyncControllerProvider.notifier).sync(now: now);
  }

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    prefs = InMemoryKeyValueStore();
    addTearDown(database.close);
  });

  test('a cold start fetches everything and stores it', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);

    await syncWith(http);

    expect(await store.count(), 1);
    expect(http.paths, <String>['/api/v1/sessions']);
  });

  test('never sends updated_after, on any sync', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    final ProviderContainer container = containerFor(http);
    final SessionSyncController controller = container.read(
      sessionSyncControllerProvider.notifier,
    );

    await controller.sync(now: DateTime.utc(2026, 9, 7, 18));

    final ScriptedHttpService second = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    await containerFor(second)
        .read(sessionSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 9, 7, 18, 1));

    // A delta hard-filters deleted rows, so it can only ever add or change
    // one. Asking for it at all would make a deletion invisible.
    expect(http.queries.single.containsKey('updated_after'), isFalse);
    expect(second.queries.single.containsKey('updated_after'), isFalse);
  });

  test('pages until a short page comes back', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      _page(<Map<String, Object?>>[
        sessionJson(id: 'last-session', status: 'active'),
      ]),
    ]);

    await syncWith(http);

    expect(http.paths, hasLength(2));
    expect(http.queries[0]['offset'], 0);
    expect(http.queries[1]['offset'], SessionsApi.pageSize);
  });

  test('survives the same session appearing on two pages', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[
        ...List<Map<String, Object?>>.generate(
          SessionsApi.pageSize - 1,
          (int i) => sessionJson(id: 'generated-session-$i', status: 'active'),
        ),
        sessionJson(id: 'repeat-session', status: 'active'),
      ]),
      _page(<Map<String, Object?>>[
        sessionJson(id: 'repeat-session', status: 'active'),
        sessionJson(id: 'final-session', status: 'active'),
      ]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(container.read(sessionSyncControllerProvider).failure, isNull);
    // The repeat is collapsed, not stored twice.
    expect(await store.count(), SessionsApi.pageSize + 1);
  });

  test('a failure leaves stored data untouched and reports itself', () async {
    await store.upsertSessions(<ApiSession>[
      ApiSession.fromJson(sessionJson()),
    ]);

    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(
      container.read(sessionSyncControllerProvider).failure,
      isA<NetworkFailure>(),
    );
    expect(await store.count(), 1, reason: 'the catalog survives a bad sync');
  });

  test('a failure midway through paging discards the partial result', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      const ServerFailure(statusCode: 500),
    ]);

    await syncWith(http);

    expect(await store.count(), 0);
  });

  test('a session with a null track_config_id still syncs', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[
        sessionJson(trackConfigId: null, status: 'active'),
      ]),
    ]);

    await syncWith(http);

    final StoredSession? stored = await store.sessionById(sessionId);
    expect(stored, isNotNull);
    expect(stored!.trackConfigId, isNull);
  });

  test('overlapping calls do not double-fetch', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    final ProviderContainer container = containerFor(http);
    final SessionSyncController controller = container.read(
      sessionSyncControllerProvider.notifier,
    );

    await Future.wait(<Future<void>>[controller.sync(), controller.sync()]);

    expect(http.paths, hasLength(1));
  });

  group('the embedded card projection', () {
    test('is stored without a second request per row', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(summary: summaryBriefJson())]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary?.bestLapMs, 88_412);
      expect(stored.summary?.scoreOverall, 7.6);
      expect(http.paths, <String>[
        '/api/v1/sessions',
      ], reason: 'the whole point: no /summary call per session');
    });

    test('does not claim to be the full analysis', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(summary: summaryBriefJson())]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(
        stored!.summary!.isDetailed,
        isFalse,
        reason: 'the summary screen must still fetch the real thing',
      );
    });

    test('never demotes a summary already fetched in full', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(summaryJson()),
      );

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(summary: summaryBriefJson())]),
      ]);
      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary!.isDetailed, isTrue);
      // The columns the projection cannot carry survived the write.
      expect(stored.summary!.scorePace, 6.4);
      expect(stored.summary!.theoreticalBestMs, 86_940);
      expect(stored.summary!.scoreReasons.isEmpty, isTrue);
    });

    test('a session still being analysed carries no summary at all', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(summaryStatus: 'processing')]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.hasSummary, isFalse);
      expect(stored.summaryStatus, SummaryStatus.processing);
      expect(stored.scoring, SessionScoring.running);
    });

    test('a withheld overall score is analysed, not still running', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          sessionJson(
            summary: summaryBriefJson(
              scoreOverall: null,
              scoreConfidence: 0.18,
            ),
          ),
        ]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.scoring, SessionScoring.unscored);
      expect(stored.summary!.scoreConfidence, 0.18);
    });

    test('a re-score keeps the previous numbers on screen', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          sessionJson(summaryStatus: 'processing', summary: summaryBriefJson()),
        ]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summaryStatus, SummaryStatus.processing);
      expect(
        stored.scoring,
        SessionScoring.scored,
        reason: 'blanking a card mid-re-score is worse than a stale number',
      );
    });

    test('an exhausted failure is stalled, and a first one is not', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          sessionJson(
            id: 'retrying',
            summaryStatus: 'failed',
            summaryAttempts: 1,
          ),
          sessionJson(
            id: 'given-up',
            summaryStatus: 'failed',
            summaryAttempts: SummaryStatus.maxAttempts,
          ),
        ]),
      ]);

      await syncWith(http);

      expect((await store.sessionById('retrying'))!.analysisStalled, isFalse);
      expect((await store.sessionById('given-up'))!.analysisStalled, isTrue);
    });
  });

  group('deletion reconciliation', () {
    test('a session deleted upstream goes on the very next sync', () async {
      final DateTime firstRun = DateTime.utc(2026, 9, 7, 18, 30);
      await syncWith(
        ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[
            sessionJson(id: 'stays'),
            sessionJson(id: 'vanishes'),
          ]),
        ]),
        now: firstRun,
      );
      expect(await store.count(), 2);

      // Minutes later, not a day: there is no rebuild interval to wait out any
      // more, because there is nothing else the sync could have been doing.
      await syncWith(
        ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson(id: 'stays')]),
        ]),
        now: firstRun.add(const Duration(minutes: 1)),
      );

      expect(await store.count(), 1);
      expect(await store.sessionById('vanishes'), isNull);
    });

    test('a sync keeps the detailed summaries it already has', () async {
      await syncWith(
        ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson()]),
        ]),
        now: DateTime.utc(2026, 9, 7, 18, 30),
      );
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(summaryJson()),
      );

      await syncWith(
        ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson()]),
        ]),
        now: DateTime.utc(2026, 9, 8, 18, 30),
      );

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary!.isDetailed, isTrue);
      expect(stored.summary!.scorePace, 6.4);
    });
  });

  group('refreshManually', () {
    test('issues a real request on the first call', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
      ]);
      final ProviderContainer container = containerFor(http);

      await container
          .read(sessionSyncControllerProvider.notifier)
          .refreshManually(now: DateTime.utc(2026, 7, 25));

      expect(http.paths, <String>['/api/v1/sessions']);
      expect(await store.count(), 1);
    });

    test(
      'a second call inside the cooldown issues no request, but still completes',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
        ]);
        final ProviderContainer container = containerFor(http);
        final SessionSyncController controller = container.read(
          sessionSyncControllerProvider.notifier,
        );
        final DateTime first = DateTime.utc(2026, 7, 25);

        await controller.refreshManually(now: first);
        await controller.refreshManually(
          now: first.add(const Duration(seconds: 5)),
        );

        expect(http.paths, hasLength(1));
      },
    );
  });
}
