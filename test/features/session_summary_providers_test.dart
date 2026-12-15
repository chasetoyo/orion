import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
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

    test('a summary re-scored while on screen is fetched again', () async {
      final DateTime scored = DateTime.utc(2026, 9, 20, 14, 30);
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson()),
      ]);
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

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        summaryJson(),
      ]);
      // As a screen does: a lasting listener on the fetch.
      final ProviderContainer container = containerFor(http)
        ..listen(sessionSummaryFetchProvider(sessionId), (_, _) {});
      await container.read(sessionSummaryFetchProvider(sessionId).future);
      await container.read(sessionByIdProvider(sessionId).future);
      expect(http.paths, isEmpty, reason: 'cached and current');

      // Another device deleted an earlier session; the feed brings this one
      // back re-scored.
      await store.applyChanges(<ApiSession>[
        ApiSession.fromJson(
          sessionJson(
            summary: summaryBriefJson(
              computedAt: scored.add(const Duration(minutes: 3)),
            ),
          ),
        ),
      ], const <String>[]);
      await pumpEventQueue();
      await container.read(sessionByIdProvider(sessionId).future);
      await container.read(sessionSummaryFetchProvider(sessionId).future);

      expect(http.paths, <String>['/api/v1/sessions/$sessionId/summary']);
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
          summaryComputingJson(),
        ]);
        final ProviderContainer container = containerFor(http);

        final SessionSummaryFetch fetch = await container.read(
          sessionSummaryFetchProvider(sessionId).future,
        );

        // A 202 is a state, not an error: Perseus scores in the background,
        // so the summary is genuinely on its way.
        expect(fetch.isComputing, isTrue);
        expect(fetch.failure, isNull);
        expect((await store.sessionById(sessionId))!.hasSummary, isFalse);
      },
    );
  });

  /// The polling tests run against the in-memory fake rather than drift: a
  /// fake clock and a real SQLite file do not mix, and what is under test here
  /// is the timer, not the store.
  group('sessionSummaryFetchProvider polling', () {
    late FakeSessionStore fake;

    setUp(() {
      fake = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
    });

    /// A container that is already listening.
    ///
    /// The subscription is the point: an `autoDispose` provider with no
    /// listener is torn down between ticks, so a polling test that only read
    /// it once would be measuring nothing.
    ProviderContainer listening(ScriptedHttpService http) {
      final ProviderContainer container =
          ProviderContainer(
            overrides: <Override>[
              httpServiceProvider.overrideWithValue(http),
              sessionStoreProvider.overrideWithValue(fake),
            ],
          )..listen<AsyncValue<SessionSummaryFetch>>(
            sessionSummaryFetchProvider(sessionId),
            (_, _) {},
            fireImmediately: true,
          );
      addTearDown(container.dispose);
      return container;
    }

    test('a still-computing response is retried, not abandoned', () {
      fakeAsync((FakeAsync async) {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          summaryComputingJson(),
          summaryJson(),
        ]);
        listening(http);

        async.flushMicrotasks();
        expect(http.paths, hasLength(1));

        // The screen is still open, and the answer arrives on its own rather
        // than making a driver leave and come back for it.
        async
          ..elapse(SessionSummaryFetchController.retryInterval)
          ..flushMicrotasks();
        expect(http.paths, hasLength(2));
      });
    });

    test(
      'polling is bounded rather than running for as long as the screen is',
      () {
        fakeAsync((FakeAsync async) {
          // Scoring that never finishes answers 202 forever, and an unbounded
          // timer against it would run for as long as the screen stayed open.
          final ScriptedHttpService http = ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{'/summary': summaryComputingJson()},
          );
          listening(http);

          async
            ..flushMicrotasks()
            ..elapse(const Duration(minutes: 10))
            ..flushMicrotasks();

          expect(http.paths.length, lessThanOrEqualTo(12));
        });
      },
    );

    test('a session the server gave up on is asked about once, not polled', () {
      fakeAsync((FakeAsync async) {
        // Nothing is working on it, so a minute of requests cannot change the
        // answer.
        fake = FakeSessionStore(<StoredSession>[
          storedSession(
            id: sessionId,
            summaryStatus: SummaryStatus.failed,
            summaryAttempts: SummaryStatus.maxAttempts,
          ),
        ]);
        final ScriptedHttpService http = ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{'/summary': summaryComputingJson()},
        );
        listening(http);

        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 2))
          ..flushMicrotasks();

        expect(http.paths, hasLength(1));
      });
    });

    test('a deleted session is reported once, never polled', () {
      fakeAsync((FakeAsync async) {
        // Perseus soft-deletes, so this 404s for good. Asking twelve more
        // times over the next minute cannot bring the session back.
        final ScriptedHttpService http = ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{'/summary': const NotFoundFailure()},
        );
        final ProviderContainer container = listening(http);

        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 2))
          ..flushMicrotasks();

        expect(http.paths, hasLength(1));
        expect(
          container
              .read(sessionSummaryFetchProvider(sessionId))
              .valueOrNull
              ?.failure,
          isA<NotFoundFailure>(),
        );
      });
    });

    test('a session the server still has open reads as still scoring', () {
      fakeAsync((FakeAsync async) {
        // The other thing a 404 means here. Nothing has gone wrong and there
        // is nothing to apologise for — but it will not close while the driver
        // watches this screen, so it isn't polled either.
        fake = FakeSessionStore(<StoredSession>[
          storedSession(id: sessionId, status: SessionStatus.active),
        ]);
        final ScriptedHttpService http = ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{'/summary': const NotFoundFailure()},
        );
        final ProviderContainer container = listening(http);

        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 2))
          ..flushMicrotasks();

        final SessionSummaryFetch? fetch = container
            .read(sessionSummaryFetchProvider(sessionId))
            .valueOrNull;
        expect(http.paths, hasLength(1));
        expect(fetch?.isComputing, isTrue);
        expect(fetch?.failure, isNull);
      });
    });

    test('a transport failure is reported and not retried on a timer', () {
      fakeAsync((FakeAsync async) {
        final ScriptedHttpService http = ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{'/summary': const NetworkFailure()},
        );
        final ProviderContainer container = listening(http);

        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 2))
          ..flushMicrotasks();

        // A driver in a paddock with no signal does not need a request every
        // five seconds, and the screen has something to say either way.
        expect(http.paths, hasLength(1));
        expect(
          container
              .read(sessionSummaryFetchProvider(sessionId))
              .valueOrNull
              ?.failure,
          isA<NetworkFailure>(),
        );
      });
    });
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
