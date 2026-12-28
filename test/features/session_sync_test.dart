import 'dart:async';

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

import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// One page of `GET /api/v1/sessions`.
Map<String, Object?> _page(List<Map<String, Object?>> sessions, {int? total}) {
  return <String, Object?>{
    'sessions': sessions,
    'limit': SessionsApi.pageSize,
    'offset': 0,
    'total_count': total ?? sessions.length,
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

  Future<void> syncWith(ScriptedHttpService http) {
    return containerFor(
      http,
    ).read(sessionSyncControllerProvider.notifier).sync();
  }

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    prefs = InMemoryKeyValueStore();
    addTearDown(database.close);
  });

  test('a cold start fetches everything and stores it', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);

    await syncWith(http);

    expect(await store.count(), 1);
    // The feed is tried first; a Perseus without it answers 404.
    expect(http.paths, <String>[
      '/api/v1/sessions/changes',
      '/api/v1/sessions',
    ]);
  });

  test('a sync that sign-out overtook saves nothing', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(
        sessions: <Map<String, Object?>>[sessionJson(status: 'active')],
      ),
      sessionChangesJson(resyncRequired: true),
      _page(<Map<String, Object?>>[sessionJson(id: 'next-account')]),
    ])..gate = Completer<void>();
    final ProviderContainer container = containerFor(http);
    final Future<void> syncing = container
        .read(sessionSyncControllerProvider.notifier)
        .sync();
    await pumpEventQueue();

    container.invalidate(sessionSyncControllerProvider);
    http.gate!.complete();
    await syncing;

    expect(await store.count(), 0);
    expect(prefs.keys(), isEmpty);

    // The next account is not locked out by the abandoned sync.
    await container.read(sessionSyncControllerProvider.notifier).sync();
    expect(await store.count(), 1);
    expect(prefs.getString('sessions.changeSince'), isNotNull);
  });

  test('never sends updated_after, on any sync', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    final ProviderContainer container = containerFor(http);
    final SessionSyncController controller = container.read(
      sessionSyncControllerProvider.notifier,
    );

    await controller.sync();

    final ScriptedHttpService second = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    await containerFor(
      second,
    ).read(sessionSyncControllerProvider.notifier).sync();

    // A delta hard-filters deleted rows, so it can only ever add or change
    // one. Asking for it at all would make a deletion invisible.
    expect(http.queries.last.containsKey('updated_after'), isFalse);
    expect(second.queries.last.containsKey('updated_after'), isFalse);
  });

  test('pages until a short page comes back', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
      _page(_fullPage()),
      _page(<Map<String, Object?>>[
        sessionJson(id: 'last-session', status: 'active'),
      ], total: SessionsApi.pageSize + 1),
    ]);

    await syncWith(http);

    expect(http.paths, hasLength(3));
    expect(http.queries[1]['offset'], 0);
    expect(http.queries[2]['offset'], SessionsApi.pageSize);
  });

  test('survives the same session appearing on two pages', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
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
      ], total: SessionsApi.pageSize + 1),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(container.read(sessionSyncControllerProvider).failure, isNull);
    // The repeat is collapsed, not stored twice.
    expect(await store.count(), SessionsApi.pageSize + 1);
  });

  group('a rebuild confirms the listing against the server total', () {
    const String sinceKey = 'sessions.changeSince';
    final DateTime serverTime = DateTime.utc(2026, 10, 2, 9);

    List<Map<String, Object?>> rows(int n) => <Map<String, Object?>>[
      for (int i = 0; i < n; i++)
        sessionJson(id: 'row-$i', trackConfigId: null, status: 'active'),
    ];

    test(
      'a walk that disagrees is read again, and the second one is kept',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true, serverTime: serverTime),
          // A row slipped past an offset boundary: 2 collected, 3 reported.
          _page(rows(2), total: 3),
          _page(rows(3)),
        ]);

        await syncWith(http);

        expect(await store.count(), 3);
        expect(http.paths, <String>[
          '/api/v1/sessions/changes',
          '/api/v1/sessions',
          '/api/v1/sessions',
        ]);
        expect(prefs.getString(sinceKey), serverTime.toIso8601String());
      },
    );

    test(
      'a walk that never agrees keeps what it read but saves no time',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true, serverTime: serverTime),
          _page(rows(2), total: 3),
          _page(rows(2), total: 3),
          _page(rows(2), total: 3),
        ]);

        await syncWith(http);

        expect(await store.count(), 2);
        expect(
          prefs.getString(sinceKey),
          isNull,
          reason: 'the next sync rebuilds again rather than trusting this one',
        );
      },
    );
  });

  test('a failure leaves stored data untouched and reports itself', () async {
    await store.upsertSessions(<ApiSession>[
      ApiSession.fromJson(sessionJson()),
    ]);

    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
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
      sessionChangesJson(resyncRequired: true),
      _page(_fullPage()),
      const ServerFailure(statusCode: 500),
    ]);

    await syncWith(http);

    expect(await store.count(), 0);
  });

  test('a session with a null track_config_id still syncs', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      sessionChangesJson(resyncRequired: true),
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
      sessionChangesJson(resyncRequired: true),
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    final ProviderContainer container = containerFor(http);
    final SessionSyncController controller = container.read(
      sessionSyncControllerProvider.notifier,
    );

    await Future.wait(<Future<void>>[controller.sync(), controller.sync()]);

    expect(
      http.paths,
      hasLength(2),
      reason: 'one walk: the feed, then the list',
    );
  });

  group('the embedded card projection', () {
    test('is stored without a second request per row', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionChangesJson(resyncRequired: true),
        _page(<Map<String, Object?>>[sessionJson(summary: summaryBriefJson())]),
      ]);

      await syncWith(http);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary?.bestLapMs, 88_412);
      expect(stored.summary?.scoreOverall, 7.6);
      expect(http.paths, <String>[
        '/api/v1/sessions/changes',
        '/api/v1/sessions',
      ], reason: 'the whole point: no /summary call per session');
    });

    test('does not claim to be the full analysis', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionChangesJson(resyncRequired: true),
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
        sessionChangesJson(resyncRequired: true),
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
        sessionChangesJson(resyncRequired: true),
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
        sessionChangesJson(resyncRequired: true),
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
        sessionChangesJson(resyncRequired: true),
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
        sessionChangesJson(resyncRequired: true),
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
      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          _page(<Map<String, Object?>>[
            sessionJson(id: 'stays'),
            sessionJson(id: 'vanishes'),
          ]),
        ]),
      );
      expect(await store.count(), 2);

      // Minutes later, not a day: there is no rebuild interval to wait out any
      // more, because there is nothing else the sync could have been doing.
      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          _page(<Map<String, Object?>>[sessionJson(id: 'stays')]),
        ]),
      );

      expect(await store.count(), 1);
      expect(await store.sessionById('vanishes'), isNull);
    });

    test('a sync keeps the detailed summaries it already has', () async {
      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          _page(<Map<String, Object?>>[sessionJson()]),
        ]),
      );
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(summaryJson()),
      );

      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          _page(<Map<String, Object?>>[sessionJson()]),
        ]),
      );

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary!.isDetailed, isTrue);
      expect(stored.summary!.scorePace, 6.4);
    });
  });

  group('refreshManually', () {
    test('issues a real request on the first call', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionChangesJson(resyncRequired: true),
        _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
      ]);
      final ProviderContainer container = containerFor(http);

      await container
          .read(sessionSyncControllerProvider.notifier)
          .refreshManually(now: DateTime.utc(2026, 7, 25));

      // The feed is tried first; a Perseus without it answers 404.
      expect(http.paths, <String>[
        '/api/v1/sessions/changes',
        '/api/v1/sessions',
      ]);
      expect(await store.count(), 1);
    });

    test(
      'a second call inside the cooldown issues no request, but still completes',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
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

        expect(http.paths, hasLength(2), reason: 'one sync: feed, then list');
      },
    );
  });

  group('change feed', () {
    const String sinceKey = 'sessions.changeSince';
    final DateTime saved = DateTime.utc(2026, 10, 1, 12);

    Future<void> haveSessions(List<String> ids) =>
        store.upsertSessions(<ApiSession>[
          for (final String id in ids) ApiSession.fromJson(sessionJson(id: id)),
        ]);

    Future<void> haveSynced(List<String> ids) async {
      await haveSessions(ids);
      await prefs.setString(sinceKey, saved.toIso8601String());
    }

    test(
      'a first sync asks without a time, rebuilds from the list and keeps the '
      'server time from before the list',
      () async {
        final DateTime serverTime = DateTime.utc(2026, 10, 2, 9);
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true, serverTime: serverTime),
          _page(<Map<String, Object?>>[sessionJson(id: 'a')]),
        ]);

        await syncWith(http);

        expect(http.paths, <String>[
          '/api/v1/sessions/changes',
          '/api/v1/sessions',
        ]);
        expect(http.queries.first.containsKey('since'), isFalse);
        expect(await store.sessionById('a'), isNotNull);
        expect(prefs.getString(sinceKey), serverTime.toIso8601String());
      },
    );

    test(
      'with a saved time, one request applies the changes and the deletions',
      () async {
        await haveSynced(<String>['kept', 'gone']);
        final DateTime serverTime = DateTime.utc(2026, 10, 2, 9);
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(
            sessions: <Map<String, Object?>>[sessionJson(id: 'new')],
            deleted: <String>['gone'],
            serverTime: serverTime,
          ),
        ]);

        await syncWith(http);

        expect(http.paths, <String>['/api/v1/sessions/changes']);
        expect(http.queries.single['since'], saved.toIso8601String());
        expect(
          await store.sessionById('kept'),
          isNotNull,
          reason: 'untouched, not re-listed',
        );
        expect(await store.sessionById('gone'), isNull);
        expect(await store.sessionById('new'), isNotNull);
        expect(prefs.getString(sinceKey), serverTime.toIso8601String());
      },
    );

    test(
      'a delta of several pages is followed to the end, then the time is saved',
      () async {
        await haveSynced(<String>['gone']);
        final DateTime serverTime = DateTime.utc(2026, 10, 2, 9);
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(
            sessions: <Map<String, Object?>>[sessionJson(id: 'a')],
            deleted: <String>['gone'],
            serverTime: serverTime,
            nextCursor: 'page-2',
          ),
          sessionChangesJson(
            sessions: <Map<String, Object?>>[sessionJson(id: 'b')],
            serverTime: serverTime,
            nextCursor: 'page-3',
          ),
          sessionChangesJson(
            sessions: <Map<String, Object?>>[sessionJson(id: 'c')],
            serverTime: serverTime,
          ),
        ]);

        await syncWith(http);

        expect(http.paths, everyElement('/api/v1/sessions/changes'));
        expect(
          http.queries.map((Map<String, Object?> q) => q['cursor']),
          <Object?>[null, 'page-2', 'page-3'],
        );
        expect(
          http.queries.map((Map<String, Object?> q) => q['since']).toSet(),
          <Object?>{saved.toIso8601String()},
          reason: 'every page asks from the same time',
        );
        for (final String id in <String>['a', 'b', 'c']) {
          expect(await store.sessionById(id), isNotNull);
        }
        expect(await store.sessionById('gone'), isNull);
        expect(prefs.getString(sinceKey), serverTime.toIso8601String());
      },
    );

    test(
      'a walk that fails partway keeps the old time and what it applied',
      () async {
        await haveSynced(<String>['kept']);
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(
            sessions: <Map<String, Object?>>[sessionJson(id: 'a')],
            serverTime: DateTime.utc(2026, 10, 2, 9),
            nextCursor: 'page-2',
          ),
          const NetworkFailure(),
        ]);

        await syncWith(http);

        expect(
          prefs.getString(sinceKey),
          saved.toIso8601String(),
          reason: 'the next sync repeats the walk from the same time',
        );
        expect(await store.sessionById('a'), isNotNull);
      },
    );

    test('the next since is the server time, not the phone clock', () async {
      await haveSynced(<String>['kept']);
      final DateTime serverTime = DateTime.utc(2026, 10, 1, 12, 5);

      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(serverTime: serverTime),
        ]),
      );

      expect(prefs.getString(sinceKey), serverTime.toIso8601String());
    });

    test(
      'a server that says to resync replaces the catalog, even with a saved time',
      () async {
        await haveSynced(<String>['stale']);
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          _page(<Map<String, Object?>>[sessionJson(id: 'fresh')]),
        ]);

        await syncWith(http);

        expect(http.queries.first['since'], saved.toIso8601String());
        expect(await store.sessionById('stale'), isNull);
        expect(await store.sessionById('fresh'), isNotNull);
      },
    );

    test('a saved time over an empty catalog is not trusted', () async {
      // A schema upgrade rebuilds the database but leaves preferences alone.
      await prefs.setString(sinceKey, saved.toIso8601String());
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionChangesJson(resyncRequired: true),
        _page(<Map<String, Object?>>[sessionJson(id: 'a')]),
      ]);

      await syncWith(http);

      expect(http.queries.first.containsKey('since'), isFalse);
      expect(await store.sessionById('a'), isNotNull);
    });

    test('a failed sync keeps the saved time', () async {
      await haveSynced(<String>['kept']);

      await syncWith(
        ScriptedHttpService(<Object?>[const ServerFailure(statusCode: 500)]),
      );

      expect(prefs.getString(sinceKey), saved.toIso8601String());
      expect(await store.sessionById('kept'), isNotNull);
    });

    test('a failure while listing leaves the catalog and time alone', () async {
      await haveSynced(<String>['kept']);

      await syncWith(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(resyncRequired: true),
          const NetworkFailure(),
        ]),
      );

      expect(await store.sessionById('kept'), isNotNull);
      expect(prefs.getString(sinceKey), saved.toIso8601String());
    });

    test(
      'a session re-scored on the server demotes the cached analysis',
      () async {
        await haveSynced(<String>[sessionId]);
        final DateTime scored = DateTime.utc(2026, 9, 20, 14, 30);
        await store.upsertSummary(
          sessionId,
          ApiSessionSummary.fromJson(
            summaryJson(
              overrides: <String, Object?>{
                'computed_at': scored.toIso8601String(),
              },
            ),
          ),
        );
        await store.seedLaps(sessionId, <ApiLap>[
          ApiLap.fromJson(
            lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88_412),
          ),
        ]);

        Future<void> deliver(DateTime stamp) => syncWith(
          ScriptedHttpService(<Object?>[
            sessionChangesJson(
              sessions: <Map<String, Object?>>[
                sessionJson(
                  summary: summaryBriefJson(
                    scoreOverall: 6.9,
                    computedAt: stamp,
                  ),
                ),
              ],
            ),
          ]),
        );

        // The same stamp, as the one-minute overlap resends it: nothing was
        // recomputed, so the analysis is kept.
        await deliver(scored);
        expect(
          (await store.sessionById(sessionId))!.summary!.isDetailed,
          isTrue,
        );
        expect(await store.savedLaps(sessionId), hasLength(1));

        await deliver(scored.add(const Duration(minutes: 5)));
        final StoredSession after = (await store.sessionById(sessionId))!;
        expect(
          after.summary!.isDetailed,
          isFalse,
          reason: 'refetched when next shown',
        );
        expect(after.summary!.isOutdated, isTrue);
        expect(after.summary!.scoreOverall, 6.9);
        expect(
          await store.savedLaps(sessionId),
          hasLength(1),
          reason: 'still readable with no signal',
        );
      },
    );

    test('live views refetch only when something changed', () async {
      await haveSynced(<String>['kept']);
      final ProviderContainer container = containerFor(
        ScriptedHttpService(<Object?>[
          sessionChangesJson(),
          sessionChangesJson(deleted: <String>['x']),
        ]),
      );
      final SessionSyncController controller = container.read(
        sessionSyncControllerProvider.notifier,
      );

      await controller.sync();
      expect(container.read(sessionDataVersionProvider), 0);
      await controller.sync();
      expect(container.read(sessionDataVersionProvider), 1);
    });
  });
}
