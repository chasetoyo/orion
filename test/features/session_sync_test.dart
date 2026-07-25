import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/core/storage/key_value_store.dart';
import 'package:raceline/core/storage/storage_providers.dart';
import 'package:raceline/features/sessions/application/session_sync_controller.dart';
import 'package:raceline/services/api/models/api_session.dart';
import 'package:raceline/services/api/sessions_api.dart';
import 'package:raceline/services/database/database_providers.dart';
import 'package:raceline/services/database/drift/app_database.dart';
import 'package:raceline/services/database/drift/drift_session_store.dart';
import 'package:raceline/services/database/session_store.dart';
import 'package:raceline/services/database/stored_session.dart';
import 'package:raceline/services/http/http_providers.dart';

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
///
/// `status: 'active'` throughout: these fixtures drive pagination tests, not
/// the summary backfill, and an active session is never in
/// `sessionIdsMissingSummary` — there's nothing to score yet — so the script
/// doesn't also need a `/summary` response per row.
List<Map<String, Object?>> _fullPage() {
  return <Map<String, Object?>>[
    for (int i = 0; i < SessionsApi.pageSize; i++)
      sessionJson(id: 'generated-session-$i', trackConfigId: null, status: 'active'),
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
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(await store.count(), 1);
    expect(http.paths, <String>['/api/v1/sessions']);
  });

  test('there is no updated_after — sessions has none to send', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(
      http.queries.single.containsKey('updated_after'),
      isFalse,
    );
  });

  test('pages until a short page comes back', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      _page(<Map<String, Object?>>[
        sessionJson(id: 'last-session', status: 'active'),
      ]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    // The two /sessions pages are the only requests — every fixture session
    // here is active, so none of them appear in sessionIdsMissingSummary.
    expect(
      http.paths.where((String p) => p == '/api/v1/sessions'),
      hasLength(2),
    );
    expect(http.queries[0]['offset'], 0);
    expect(http.queries[1]['offset'], SessionsApi.pageSize);
  });

  test('survives the same session appearing on two pages', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[
        ...List<Map<String, Object?>>.generate(
          SessionsApi.pageSize - 1,
          (int i) =>
              sessionJson(id: 'generated-session-$i', status: 'active'),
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

    expect(
      container.read(sessionSyncControllerProvider).failure,
      isNull,
    );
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
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

    expect(await store.count(), 0);
  });

  test(
    'every sync catches a deletion — there is no weekly-only rebuild',
    () async {
      final ScriptedHttpService firstSync = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          sessionJson(id: 'stays', status: 'active'),
          sessionJson(id: 'vanishes', status: 'active'),
        ]),
      ]);
      await containerFor(
        firstSync,
      ).read(sessionSyncControllerProvider.notifier).sync();
      expect(await store.count(), 2);

      // The next sync's complete list no longer includes "vanishes" — since
      // this endpoint has no incremental filter, that list is already the
      // full truth, so the very next sync must drop it, not wait a week.
      final ScriptedHttpService secondSync = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          sessionJson(id: 'stays', status: 'active'),
        ]),
      ]);
      await containerFor(
        secondSync,
      ).read(sessionSyncControllerProvider.notifier).sync();

      expect(await store.count(), 1);
      expect(await store.sessionById('vanishes'), isNull);
    },
  );

  test('a session with a null track_config_id still syncs', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[
        sessionJson(trackConfigId: null, status: 'active'),
      ]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(sessionSyncControllerProvider.notifier).sync();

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

    expect(
      http.paths.where((String p) => p == '/api/v1/sessions'),
      hasLength(1),
    );
  });

  group('summary backfill', () {
    test('fetches a summary for every closed session with none cached', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson()]),
        summaryJson(),
      ]);
      final ProviderContainer container = containerFor(http);

      await container.read(sessionSyncControllerProvider.notifier).sync();

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.hasSummary, isTrue);
      expect(stored.summary!.bestLapMs, 88412);
    });

    test('makes no /summary calls when nothing is missing', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[sessionJson(status: 'active')]),
      ]);
      final ProviderContainer container = containerFor(http);

      await container.read(sessionSyncControllerProvider.notifier).sync();

      expect(http.paths, <String>['/api/v1/sessions']);
    });

    test('backfills every missing session across more than one batch', () async {
      const int missingCount = 8; // more than the concurrency cap of 6
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<Map<String, Object?>>[
          for (int i = 0; i < missingCount; i++)
            sessionJson(id: 'session-$i'),
        ]),
        for (int i = 0; i < missingCount; i++) summaryJson(id: 'session-$i'),
      ]);
      final ProviderContainer container = containerFor(http);

      await container.read(sessionSyncControllerProvider.notifier).sync();

      expect(await store.sessionIdsMissingSummary(), isEmpty);
    });

    test(
      'a still-computing summary leaves the session summary-less, not failed',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson()]),
          summaryComputingJson,
        ]);
        final ProviderContainer container = containerFor(http);

        await container.read(sessionSyncControllerProvider.notifier).sync();

        expect(
          container.read(sessionSyncControllerProvider).failure,
          isNull,
        );
        expect(
          await store.sessionIdsMissingSummary(),
          contains(sessionId),
        );
      },
    );

    test(
      'a failed summary request does not fail the overall sync',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _page(<Map<String, Object?>>[sessionJson()]),
          const ServerFailure(statusCode: 500),
        ]);
        final ProviderContainer container = containerFor(http);

        await container.read(sessionSyncControllerProvider.notifier).sync();

        expect(
          container.read(sessionSyncControllerProvider).failure,
          isNull,
        );
        expect(
          await store.sessionIdsMissingSummary(),
          contains(sessionId),
          reason: 'left for the next sync to retry',
        );
      },
    );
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
