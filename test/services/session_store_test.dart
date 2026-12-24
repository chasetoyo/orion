import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/drift/drift_track_store.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/track_store.dart';

import '../support/session_fixtures.dart';
import '../support/track_fixtures.dart';

void main() {
  late AppDatabase database;
  late SessionStore store;
  late TrackStore trackStore;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftSessionStore(database);
    trackStore = DriftTrackStore(database);
    addTearDown(database.close);
  });

  group('upsertSessions', () {
    test('stores a session', () async {
      await store.upsertSessions(<ApiSession>[session()]);

      expect(await store.count(), 1);
      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored, isNotNull);
      expect(stored!.status, SessionStatus.closed);
    });

    test('is idempotent across a repeated page', () async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertSessions(<ApiSession>[session()]);

      expect(await store.count(), 1);
    });
  });

  group('replaceAll', () {
    test('swaps the catalog wholesale', () async {
      await store.upsertSessions(<ApiSession>[
        session(),
        session(id: 'other-session'),
      ]);
      expect(await store.count(), 2);

      await store.replaceAll(<ApiSession>[session()]);

      expect(await store.count(), 1);
    });
  });

  group('the four-table join', () {
    test('resolves track and config name when the config is cached', () async {
      await trackStore.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);
      await store.upsertSessions(<ApiSession>[
        session(configId: '$summitPointId-config-0'),
      ]);

      final StoredSession? stored = await store.sessionById(sessionId);

      expect(stored!.trackName, 'Summit Point');
      expect(stored.configName, 'Club');
    });

    test('a null track_config_id lists with null names, not dropped', () async {
      await store.upsertSessions(<ApiSession>[session(configId: null)]);

      final StoredSession? stored = await store.sessionById(sessionId);

      expect(stored, isNotNull);
      expect(stored!.trackName, isNull);
      expect(stored.configName, isNull);
    });

    test('a config not yet in the local cache lists with null names', () async {
      // Track sync hasn't run — the config the session points at simply
      // isn't in TrackConfigRows yet.
      await store.upsertSessions(<ApiSession>[
        session(configId: 'not-cached-config'),
      ]);

      final StoredSession? stored = await store.sessionById(sessionId);

      expect(stored, isNotNull);
      expect(stored!.trackName, isNull);
      expect(stored.configName, isNull);
    });

    test('a cached config whose own track is missing still lists', () async {
      // The config exists locally but its parent track doesn't — a gap the
      // outer join must survive independently of the two cases above.
      await database
          .into(database.trackConfigRows)
          .insert(
            TrackConfigRowsCompanion.insert(
              id: 'orphan-config',
              trackId: 'missing-track',
              name: 'Orphan Layout',
              isDefault: const Value(true),
              official: const Value(true),
            ),
          );
      await store.upsertSessions(<ApiSession>[
        session(configId: 'orphan-config'),
      ]);

      final StoredSession? stored = await store.sessionById(sessionId);

      expect(stored, isNotNull);
      expect(stored!.configName, 'Orphan Layout');
      expect(stored.trackName, isNull);
    });

    test('attaches the summary once one is upserted', () async {
      await store.upsertSessions(<ApiSession>[session()]);
      expect((await store.sessionById(sessionId))!.hasSummary, isFalse);

      await store.upsertSummary(sessionId, summary());

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.hasSummary, isTrue);
      expect(stored.summary!.bestLap!.milliseconds, 88412);
      expect(stored.summary!.scoreOverall, 7.6);
      expect(stored.summary!.maxLatG, 1.12);
      expect(stored.summary!.maxLongG, 0.87);
      expect(stored.summary!.peakG, 1.18);
    });

    test(
      'keeps the trace channels, and null when the server sent none',
      () async {
        await store.upsertSessions(<ApiSession>[session()]);
        await store.upsertSummary(
          sessionId,
          ApiSessionSummary.fromJson(<String, Object?>{
            ...summaryJson(),
            'trace_channels': <String>['speed', 'obd:Engine RPM'],
          }),
        );
        expect(
          (await store.sessionById(sessionId))!.summary!.traceChannels,
          <String>['speed', 'obd:Engine RPM'],
        );

        await store.upsertSummary(sessionId, summary());
        expect(
          (await store.sessionById(sessionId))!.summary!.traceChannels,
          isNull,
        );
      },
    );

    test('re-upserting a summary replaces it in place', () async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertSummary(sessionId, summary());
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(<String, Object?>{
          ...summaryJson(),
          'score_overall': 9.1,
        }),
      );

      expect((await store.sessionById(sessionId))!.summary!.scoreOverall, 9.1);
    });
  });

  group('laps', () {
    test('replaces wholesale and orders by lap number', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000)),
      ]);

      final List<StoredLap> laps = await store.lapsFor(sessionId);

      expect(laps.map((StoredLap l) => l.lapNumber), <int>[0, 1]);
      expect(laps.first.isOutLap, isTrue);
    });

    test('a re-sync drops laps no longer sent', () async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000)),
        ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
      ]);

      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000)),
      ]);

      expect(await store.lapsFor(sessionId), hasLength(1));
    });
  });

  group('samples', () {
    test('round-trips through one lap, ordered by elapsed time', () async {
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 2, lat: 39.24, lng: -77.96, lapNumber: 1),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
      ]);

      final List<StoredSample> samples = await store.samplesFor(sessionId, 1);

      expect(samples.map((StoredSample s) => s.elapsedS), <double>[1, 2]);
    });

    test('a cached sample keeps its milliseconds', () async {
      final Map<String, Object?> json = sampleJson(
        elapsedS: 1,
        lat: 39.23,
        lng: -77.97,
        lapNumber: 1,
      )..['recorded_at'] = '2026-07-20T14:00:00.123Z';
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(json),
      ]);

      final List<StoredSample> samples = await store.samplesFor(sessionId, 1);

      expect(
        samples.single.recordedAt,
        DateTime.utc(2026, 7, 20, 14, 0, 0, 123),
      );
    });

    test('a sample round-trips its engine channels', () async {
      // The gap that made playback unable to show any of this: the wire model
      // parsed `obd` and the cache dropped it on the floor.
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(
            elapsedS: 1,
            lat: 39.23,
            lng: -77.97,
            lapNumber: 1,
            obd: <String, Object?>{'Engine RPM': 3200, 'Throttle (%)': 40.5},
          ),
        ),
      ]);

      final StoredSample sample = (await store.samplesFor(sessionId, 1)).single;

      expect(sample.obd, <String, double>{
        'Engine RPM': 3200,
        'Throttle (%)': 40.5,
      });
      expect(sample.obdUpdate, isTrue);
    });

    test(
      'a sample with no engine data stores null, not an empty map',
      () async {
        // Sparse by design — most samples carry no fresh reading, and an empty
        // JSON object per row would be storage spent to say nothing.
        await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
          ApiTelemetrySample.fromJson(
            sampleJson(elapsedS: 1, lat: 39.23, lng: -77.97, lapNumber: 1),
          ),
        ]);

        final StoredSample sample = (await store.samplesFor(
          sessionId,
          1,
        )).single;

        expect(sample.obd, isNull);
        expect(sample.obdUpdate, isFalse);
      },
    );

    test('samples for a different lap do not collide', () async {
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
      ]);
      await store.upsertSamples(sessionId, 2, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.25, lng: -77.95, lapNumber: 2),
        ),
      ]);

      expect(await store.samplesFor(sessionId, 1), hasLength(1));
      expect(await store.samplesFor(sessionId, 2), hasLength(1));
    });

    test('re-upserting the same lap replaces it, not appends', () async {
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
      ]);
      await store.upsertSamples(sessionId, 1, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 1, lat: 39.23, lng: -77.97, lapNumber: 1),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 2, lat: 39.24, lng: -77.96, lapNumber: 1),
        ),
      ]);

      expect(await store.samplesFor(sessionId, 1), hasLength(2));
    });
  });

  group('the embedded card projection', () {
    test('is written by upsertSessions, with no separate call', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson(summary: summaryBriefJson())),
      ]);

      final StoredSession? stored = await store.sessionById(sessionId);
      expect(stored!.summary!.bestLapMs, 88_412);
      expect(stored.summary!.lapCount, 8);
      expect(stored.summary!.isDetailed, isFalse);
    });

    test('is written by replaceAll too', () async {
      await store.replaceAll(<ApiSession>[
        ApiSession.fromJson(sessionJson(summary: summaryBriefJson())),
      ]);

      expect((await store.sessionById(sessionId))!.summary!.topSpeedMph, 118.4);
    });

    test('leaves a detailed summary detailed, and its columns alone', () async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertSummary(sessionId, summary());

      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(
          sessionJson(summary: summaryBriefJson(bestLapMs: 87_000)),
        ),
      ]);

      final StoredSessionSummary stored = (await store.sessionById(
        sessionId,
      ))!.summary!;
      expect(stored.isDetailed, isTrue, reason: 'a projection cannot demote');
      // Refreshed by the projection...
      expect(stored.bestLapMs, 87_000);
      // ...and everything it has no column for is untouched.
      expect(stored.scoreConsistency, 7.9);
      expect(stored.paceReferenceMs, 86_300);
      expect(stored.cornerCount, 11);
    });

    test('keeps the overall reason in step, and the others alone', () async {
      Future<ScoreReasons> sync(Map<String, Object?> brief) async {
        await store.upsertSessions(<ApiSession>[
          ApiSession.fromJson(sessionJson(summary: brief)),
        ]);
        return (await store.sessionById(sessionId))!.summary!.scoreReasons;
      }

      final Map<String, Object?> withheld = summaryBriefJson(
        scoreOverall: null,
        scoreOverallReason: 'low_confidence',
      );

      // A row cached before the list sent a reason picks it up.
      await sync(summaryBriefJson(scoreOverall: null));
      expect(
        (await sync(withheld)).reasonFor(SessionScore.overall),
        ScoreReason.lowConfidence,
      );

      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            scoreReasons: <String, String>{'score_pace': 'no_reference'},
          ),
        ),
      );
      final ScoreReasons both = await sync(withheld);
      expect(both.reasonFor(SessionScore.overall), ScoreReason.lowConfidence);
      expect(both.reasonFor(SessionScore.pace), ScoreReason.noReference);

      // Scored now, so nothing is left to explain.
      final ScoreReasons scored = await sync(summaryBriefJson());
      expect(scored.hasReasonFor(SessionScore.overall), isFalse);
      expect(scored.reasonFor(SessionScore.pace), ScoreReason.noReference);
    });

    test('a later detailed fetch upgrades a projection in place', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson(summary: summaryBriefJson())),
      ]);
      await store.upsertSummary(sessionId, summary());

      final StoredSessionSummary stored = (await store.sessionById(
        sessionId,
      ))!.summary!;
      expect(stored.isDetailed, isTrue);
      expect(stored.theoreticalBestMs, 86_940);
    });
  });

  test('the personal best flag round-trips and moves', () async {
    ApiSession flagged(bool best) =>
        ApiSession.fromJson(sessionJson(isPersonalBest: best));

    await store.upsertSessions(<ApiSession>[flagged(true)]);
    expect((await store.sessionById(sessionId))!.isPersonalBest, isTrue);

    await store.applyChanges(<ApiSession>[flagged(false)], const <String>[]);
    expect((await store.sessionById(sessionId))!.isPersonalBest, isFalse);
  });

  group('summary status', () {
    test('round-trips through the cache', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(
          sessionJson(summaryStatus: 'failed', summaryAttempts: 3),
        ),
      ]);

      final StoredSession stored = (await store.sessionById(sessionId))!;
      expect(stored.summaryStatus, SummaryStatus.failed);
      expect(stored.summaryAttempts, 3);
      expect(stored.analysisStalled, isTrue);
    });

    test('a status this build has never heard of reads as absent', () async {
      await store.upsertSessions(<ApiSession>[
        ApiSession.fromJson(sessionJson(summaryStatus: 'quarantined')),
      ]);

      expect((await store.sessionById(sessionId))!.summaryStatus, isNull);
    });
  });

  group('queries', () {
    test('count distinguishes a cold start from a warm one', () async {
      expect(await store.count(), 0);
      await store.upsertSessions(<ApiSession>[session()]);
      expect(await store.count(), 1);
    });

    test('sessionById returns null for an unknown id', () async {
      expect(await store.sessionById('nope'), isNull);
    });

    test('watchSessions re-emits when the catalog changes', () async {
      final Future<List<StoredSession>> populated = store
          .watchSessions()
          .firstWhere((List<StoredSession> sessions) => sessions.isNotEmpty)
          .timeout(const Duration(seconds: 5));

      await store.upsertSessions(<ApiSession>[session()]);

      expect(await populated, hasLength(1));
    });

    test('clear empties every table', () async {
      await store.upsertSessions(<ApiSession>[session()]);
      await store.upsertSummary(sessionId, summary());
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000)),
      ]);
      await store.upsertSamples(sessionId, 0, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 0),
        ),
      ]);

      await store.clear();

      expect(await store.count(), 0);
      expect(await store.lapsFor(sessionId), isEmpty);
      expect(await store.samplesFor(sessionId, 0), isEmpty);
    });
  });

  group('schema migration', () {
    test(
      'a current open on a schema-1 file rebuilds without throwing',
      () async {
        // Two AppDatabase instances, sequentially against the same file, is
        // exactly what this test needs to do — drift's multi-instance warning
        // assumes concurrent use of one QueryExecutor, which this isn't.
        final bool previousWarningSetting =
            driftRuntimeOptions.dontWarnAboutMultipleDatabases;
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
        addTearDown(() {
          driftRuntimeOptions.dontWarnAboutMultipleDatabases =
              previousWarningSetting;
        });

        final Directory tempDir = await Directory.systemTemp.createTemp(
          'orion_migration_test_',
        );
        final File dbFile = File('${tempDir.path}/legacy.sqlite');
        addTearDown(() async {
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        });

        // A genuine schema-1 file: tracks only, stamped 1. Built by stripping a
        // real file rather than by subclassing `AppDatabase` with a lower
        // `schemaVersion`, which would still run `onCreate` for every current
        // table and leave the file holding tables its stamped version says
        // cannot exist — an impossible state that the migration is entitled to
        // trip over.
        final AppDatabase legacy = AppDatabase(NativeDatabase(dbFile));
        await legacy.customStatement('SELECT 1');
        for (final String statement in const <String>[
          'DROP INDEX IF EXISTS recorded_sample_recording_lap_idx',
          'DROP TABLE IF EXISTS recorded_sample_rows',
          'DROP TABLE IF EXISTS recorded_session_rows',
          'DROP INDEX IF EXISTS sample_session_lap_idx',
          'DROP TABLE IF EXISTS sample_rows',
          'DROP TABLE IF EXISTS lap_rows',
          'DROP TABLE IF EXISTS session_summary_rows',
          'DROP TABLE IF EXISTS session_rows',
          'PRAGMA user_version = 1',
        ]) {
          await legacy.customStatement(statement);
        }
        await legacy.close();

        final AppDatabase upgraded = AppDatabase(NativeDatabase(dbFile));
        addTearDown(upgraded.close);
        final DriftSessionStore upgradedStore = DriftSessionStore(upgraded);

        // The point of the assertion isn't the number — it's that opening at
        // the current version against a version-1 file didn't throw getting
        // here.
        expect(await upgradedStore.count(), 0);
      },
    );
  });
}
