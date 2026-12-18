import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_recording_store.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';

/// Reports one schema version above the real one, so opening it on a file a
/// normal build created simulates the *next* version bump.
///
/// This is the regression that matters: schema v2 and earlier were pure cache
/// and `onUpgrade` dropped everything, which would now destroy a recorded
/// session that exists nowhere else. Bump it whenever [AppDatabase] is bumped,
/// so it keeps meaning "the version after this one".
class _NextSchemaDatabase extends AppDatabase {
  _NextSchemaDatabase(super.executor);

  @override
  int get schemaVersion => 18;
}

/// Rewrites a database's recording timestamps into the whole-second layout
/// that schemas before v16 used, so a faked old file matches a real one.
Future<void> _asWholeSeconds(AppDatabase db) async {
  for (final String sql in <String>[
    'UPDATE recorded_session_rows SET started_at = started_at / 1000, '
        'ended_at = ended_at / 1000, created_at = created_at / 1000',
    'UPDATE recorded_sample_rows SET recorded_at = recorded_at / 1000',
  ]) {
    await db.customStatement(sql);
  }
}

DateTime _at(int second) => DateTime.utc(2026, 7, 26, 10, 0, second);

RecordedSample _sample({
  required int lapNumber,
  required int second,
  double lat = 39.235,
  double lng = -77.968,
}) {
  return RecordedSample(
    lapNumber: lapNumber,
    elapsedS: second.toDouble(),
    lat: lat,
    lng: lng,
    recordedAt: _at(second),
  );
}

void main() {
  late AppDatabase database;
  late RecordingStore store;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftRecordingStore(database);
    addTearDown(database.close);
  });

  Future<String> startOne({String id = 'rec-1'}) async {
    return store.startRecording(
      id: id,
      trackConfigId: 'summit-point-club',
      sessionType: SessionType.circuit,
      startedAt: _at(0),
    );
  }

  group('recording lifecycle', () {
    test('a new recording starts in the recording state, still open', () async {
      await startOne();

      final RecordedSession? recording = await store.recordingById('rec-1');

      expect(recording, isNotNull);
      expect(recording!.uploadState, RecordingUploadState.recording);
      expect(recording.endedAt, isNull);
      expect(recording.isInterrupted, isTrue);
    });

    test('finishing moves it to pending and stamps the end', () async {
      await startOne();

      await store.finishRecording('rec-1', _at(600));

      final RecordedSession recording = (await store.recordingById('rec-1'))!;
      expect(recording.uploadState, RecordingUploadState.pending);
      expect(recording.endedAt, _at(600));
      expect(recording.duration, const Duration(minutes: 10));
      expect(recording.isInterrupted, isFalse);
    });

    test('appended samples accumulate across flushes', () async {
      await startOne();

      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 0, second: 1),
        _sample(lapNumber: 0, second: 2),
      ]);
      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 1, second: 3),
      ]);

      expect(await store.samplesFor('rec-1'), hasLength(3));
    });

    test('a lap opens unclosed and is closed by a crossing', () async {
      await startOne();

      await store.openLap('rec-1', lapNumber: 0, startedAt: _at(0));
      expect((await store.lapsFor('rec-1')).single.isClosed, isFalse);

      await store.closeLap(
        'rec-1',
        lapNumber: 0,
        endedAt: _at(60),
        durationMs: 60_000,
      );

      final RecordedLap lap = (await store.lapsFor('rec-1')).single;
      expect(lap.endedAt, _at(60));
      expect(lap.durationMs, 60_000);
    });

    test('laps come back ascending by lap number', () async {
      await startOne();
      await store.openLap('rec-1', lapNumber: 2, startedAt: _at(150));
      await store.openLap('rec-1', lapNumber: 0, startedAt: _at(0));
      await store.openLap('rec-1', lapNumber: 1, startedAt: _at(60));

      expect(
        (await store.lapsFor('rec-1')).map((RecordedLap l) => l.lapNumber),
        <int>[0, 1, 2],
      );
    });

    test('re-opening a lap moves it rather than duplicating it', () async {
      // Two rows for one lap is a 400 that rejects the whole upload, so the
      // lap number is part of the key rather than something to trust.
      await startOne();
      await store.openLap('rec-1', lapNumber: 1, startedAt: _at(60));
      await store.openLap('rec-1', lapNumber: 1, startedAt: _at(62));

      final RecordedLap lap = (await store.lapsFor('rec-1')).single;
      expect(lap.startedAt, _at(62));
    });

    test('laps are kept apart by recording', () async {
      await startOne();
      await startOne(id: 'rec-2');
      await store.openLap('rec-1', lapNumber: 0, startedAt: _at(0));
      await store.openLap('rec-2', lapNumber: 0, startedAt: _at(0));
      await store.openLap('rec-2', lapNumber: 1, startedAt: _at(60));

      expect(await store.lapsFor('rec-1'), hasLength(1));
      expect(await store.lapsFor('rec-2'), hasLength(2));
    });

    test(
      'a recording with no laps reads back empty, not as an error',
      () async {
        // Every recording made before laps were kept looks like this, and it
        // uploads without them rather than failing.
        await startOne();

        expect(await store.lapsFor('rec-1'), isEmpty);
      },
    );

    test('deleting a recording takes its laps with it', () async {
      await startOne();
      await store.openLap('rec-1', lapNumber: 0, startedAt: _at(0));

      await store.deleteRecording('rec-1');

      expect(await store.lapsFor('rec-1'), isEmpty);
    });

    test('an empty flush is a no-op, not an error', () async {
      await startOne();

      await store.appendSamples('rec-1', const <RecordedSample>[]);

      expect(await store.samplesFor('rec-1'), isEmpty);
    });

    test('samples come back ordered by recorded time', () async {
      await startOne();
      // Written out of order, as a late-delivered fix would arrive.
      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 1, second: 30),
        _sample(lapNumber: 0, second: 10),
        _sample(lapNumber: 1, second: 20),
      ]);

      final List<RecordedSample> samples = await store.samplesFor('rec-1');

      // Not cosmetic: the server takes each lap's start from whichever sample
      // for that lap comes first in the uploaded array.
      expect(samples.map((RecordedSample s) => s.elapsedS), <double>[
        10,
        20,
        30,
      ]);
    });

    test('the lap count excludes the out-lap', () async {
      await startOne();
      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 0, second: 1),
        _sample(lapNumber: 0, second: 2),
        _sample(lapNumber: 1, second: 3),
        _sample(lapNumber: 2, second: 4),
        _sample(lapNumber: 2, second: 5),
      ]);

      final RecordedSession recording = (await store.recordingById('rec-1'))!;

      expect(recording.sampleCount, 5);
      expect(recording.lapCount, 2, reason: 'lap 0 is the out-lap');
    });

    test('deleting removes the samples too', () async {
      await startOne();
      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 1, second: 1),
      ]);

      await store.deleteRecording('rec-1');

      expect(await store.recordingById('rec-1'), isNull);
      expect(await store.samplesFor('rec-1'), isEmpty);
    });
  });

  group('upload state', () {
    test('a successful upload records the remote id', () async {
      await startOne();
      await store.finishRecording('rec-1', _at(600));

      await store.setUploadState(
        'rec-1',
        RecordingUploadState.uploaded,
        remoteSessionId: 'server-session-9',
      );

      final RecordedSession recording = (await store.recordingById('rec-1'))!;
      expect(recording.uploadState, RecordingUploadState.uploaded);
      expect(recording.remoteSessionId, 'server-session-9');
    });

    test('a retry clears the previous failure message', () async {
      await startOne();
      await store.finishRecording('rec-1', _at(600));
      await store.setUploadState(
        'rec-1',
        RecordingUploadState.pending,
        failureMessage: 'no network',
      );

      await store.setUploadState('rec-1', RecordingUploadState.uploading);

      expect((await store.recordingById('rec-1'))!.failureMessage, isNull);
    });

    test('nextPendingUpload takes the oldest pending recording', () async {
      await store.startRecording(
        id: 'newer',
        trackConfigId: null,
        sessionType: SessionType.circuit,
        startedAt: _at(500),
      );
      await store.startRecording(
        id: 'older',
        trackConfigId: null,
        sessionType: SessionType.circuit,
        startedAt: _at(100),
      );
      await store.finishRecording('newer', _at(600));
      await store.finishRecording('older', _at(200));

      expect((await store.nextPendingUpload())!.id, 'older');
    });

    test('nextPendingUpload skips a recording still being written', () async {
      await startOne();

      expect(await store.nextPendingUpload(), isNull);
    });

    test('nextPendingUpload skips an ambiguous failure', () async {
      await startOne();
      await store.finishRecording('rec-1', _at(600));
      // A timeout: the request may well have landed, and backfill has no
      // idempotency key, so an automatic retry could duplicate the session.
      await store.setUploadState(
        'rec-1',
        RecordingUploadState.failed,
        failureMessage: 'timed out',
      );

      expect(await store.nextPendingUpload(), isNull);
    });

    test('an unrecognised stored state reads as failed, never as pending', () {
      // A state written by a newer build must not be picked up and uploaded
      // by an older one that doesn't understand it.
      expect(
        RecordingUploadState.fromName('some_future_state'),
        RecordingUploadState.failed,
      );
      expect(RecordingUploadState.fromName(null), RecordingUploadState.failed);
    });
  });

  group('interrupted recordings', () {
    test('a recording left open by a crash is recoverable', () async {
      await startOne();
      await store.appendSamples('rec-1', <RecordedSample>[
        _sample(lapNumber: 1, second: 1),
      ]);

      final List<RecordedSession> interrupted = await store
          .interruptedRecordings();

      expect(interrupted, hasLength(1));
      expect(interrupted.single.id, 'rec-1');
      expect(interrupted.single.sampleCount, 1);
    });

    test('a finished recording is not interrupted', () async {
      await startOne();
      await store.finishRecording('rec-1', _at(600));

      expect(await store.interruptedRecordings(), isEmpty);
    });
  });

  group('watchRecordings', () {
    test('emits newest first and re-emits on change', () async {
      final Future<List<RecordedSession>> populated = store
          .watchRecordings()
          .firstWhere((List<RecordedSession> rows) => rows.length == 2)
          .timeout(const Duration(seconds: 5));

      await store.startRecording(
        id: 'older',
        trackConfigId: null,
        sessionType: SessionType.circuit,
        startedAt: _at(100),
      );
      await store.startRecording(
        id: 'newer',
        trackConfigId: null,
        sessionType: SessionType.circuit,
        startedAt: _at(500),
      );

      expect((await populated).map((RecordedSession r) => r.id), <String>[
        'newer',
        'older',
      ]);
    });
  });

  group('schema migration', () {
    /// Both cases open two `AppDatabase` instances sequentially against one
    /// file, which is not the concurrent misuse drift's warning is about.
    void silenceMultiInstanceWarning() {
      final bool previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(() {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = previous;
      });
    }

    Future<File> temporaryDatabaseFile() async {
      final Directory dir = await Directory.systemTemp.createTemp(
        'orion_recording_migration_',
      );
      addTearDown(() async {
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      return File('${dir.path}/orion.sqlite');
    }

    test(
      'a v2 file gains the recording tables without losing tracks',
      () async {
        silenceMultiInstanceWarning();
        final File file = await temporaryDatabaseFile();

        // A genuine schema-2 file: the six cache tables and neither recording
        // table. Built by removing them from a real v3 file rather than by
        // subclassing, because a subclass still declares every v3 entity and
        // `onCreate` would create the very tables this is meant to lack.
        final AppDatabase legacy = AppDatabase(NativeDatabase(file));
        await legacy.customStatement('SELECT 1');
        await legacy.customStatement(
          'DROP INDEX IF EXISTS recorded_sample_recording_lap_idx',
        );
        await legacy.customStatement(
          'DROP TABLE IF EXISTS recorded_sample_rows',
        );
        await legacy.customStatement(
          'DROP TABLE IF EXISTS recorded_session_rows',
        );
        await legacy.customStatement('PRAGMA user_version = 2');
        await legacy.close();

        final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
        addTearDown(upgraded.close);
        final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

        // The tables didn't exist a moment ago; the point is that opening at
        // v3 created them rather than throwing.
        await upgradedStore.startRecording(
          id: 'after-upgrade',
          trackConfigId: null,
          sessionType: SessionType.circuit,
          startedAt: _at(0),
        );
        expect(await upgradedStore.recordingById('after-upgrade'), isNotNull);
      },
    );

    test('a v7 file gains session_type, backfilled to circuit', () async {
      silenceMultiInstanceWarning();
      final File file = await temporaryDatabaseFile();

      // A genuine schema-7 file: a recording written before the column
      // existed, then the column removed and the version wound back.
      final AppDatabase v7 = AppDatabase(NativeDatabase(file));
      final RecordingStore v7Store = DriftRecordingStore(v7);
      await v7Store.startRecording(
        id: 'from-v7',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: _at(0),
      );
      await v7Store.appendSamples('from-v7', <RecordedSample>[
        _sample(lapNumber: 1, second: 2),
      ]);
      await v7Store.finishRecording('from-v7', _at(600));
      await v7.customStatement(
        'ALTER TABLE recorded_session_rows DROP COLUMN session_type',
      );
      await _asWholeSeconds(v7);
      await v7.customStatement('PRAGMA user_version = 7');
      await v7.close();

      final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

      final RecordedSession? recording = await upgradedStore.recordingById(
        'from-v7',
      );
      expect(recording, isNotNull);
      // Every drive recorded before v8 was a circuit session, because
      // nothing else could be recorded then. Without the backfill it would
      // upload with no session_type and 400 forever.
      expect(recording!.sessionType, SessionType.circuit);
      expect(await upgradedStore.samplesFor('from-v7'), hasLength(1));
      expect(await upgradedStore.nextPendingUpload(), isNotNull);
    });

    test('a v3 file gains the OBD columns and keeps its samples', () async {
      silenceMultiInstanceWarning();
      final File file = await temporaryDatabaseFile();

      // A genuine schema-3 file, made by removing v4's two columns from a real
      // one — the same trick the v2 case above uses, and for the same reason.
      final AppDatabase v3 = AppDatabase(NativeDatabase(file));
      final RecordingStore v3Store = DriftRecordingStore(v3);
      await v3Store.startRecording(
        id: 'from-v3',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: _at(0),
      );
      await v3Store.appendSamples('from-v3', <RecordedSample>[
        _sample(lapNumber: 0, second: 1),
        _sample(lapNumber: 1, second: 2),
      ]);
      await v3Store.finishRecording('from-v3', _at(600));
      await v3.customStatement(
        'ALTER TABLE recorded_sample_rows DROP COLUMN obd',
      );
      await v3.customStatement(
        'ALTER TABLE recorded_sample_rows DROP COLUMN obd_update',
      );
      // v8's column too — a genuine v3 file predates it, and leaving it here
      // would make the upgrade add a column that already exists.
      await v3.customStatement(
        'ALTER TABLE recorded_session_rows DROP COLUMN session_type',
      );
      await _asWholeSeconds(v3);
      await v3.customStatement('PRAGMA user_version = 3');
      await v3.close();

      final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

      // `addColumn`, not drop-and-recreate. The samples in this table are a
      // drive that exists nowhere else, and adding a channel to them must not
      // be able to cost the drive.
      final List<RecordedSample> samples = await upgradedStore.samplesFor(
        'from-v3',
      );
      expect(samples, hasLength(2));
      expect(samples.first.lat, closeTo(39.235, 1e-9));
      expect(await upgradedStore.recordingById('from-v3'), isNotNull);

      // And the new columns really are usable, not merely absent.
      expect(samples.first.obd, isNull);
      expect(samples.first.obdUpdate, isFalse);
      await upgradedStore.appendSamples('from-v3', <RecordedSample>[
        RecordedSample(
          lapNumber: 1,
          elapsedS: 3,
          lat: 39.235,
          lng: -77.968,
          obd: const <String, double>{'Engine RPM': 4200},
          obdUpdate: true,
          recordedAt: _at(3),
        ),
      ]);
      final List<RecordedSample> after = await upgradedStore.samplesFor(
        'from-v3',
      );
      expect(after, hasLength(3));
      expect(after.last.obd, <String, double>{'Engine RPM': 4200});
      expect(after.last.obdUpdate, isTrue);
    });

    test('a v11 file gains the lap table and keeps its drive', () async {
      silenceMultiInstanceWarning();
      final File file = await temporaryDatabaseFile();

      // A genuine schema-11 file: a drive recorded and waiting to upload
      // before the device kept its lap boundaries at all.
      final AppDatabase v11 = AppDatabase(NativeDatabase(file));
      final RecordingStore v11Store = DriftRecordingStore(v11);
      await v11Store.startRecording(
        id: 'from-v11',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: _at(0),
      );
      await v11Store.appendSamples('from-v11', <RecordedSample>[
        _sample(lapNumber: 0, second: 1),
        _sample(lapNumber: 1, second: 2),
      ]);
      await v11Store.finishRecording('from-v11', _at(600));
      await v11.customStatement('DROP TABLE IF EXISTS recorded_lap_rows');
      await _asWholeSeconds(v11);
      await v11.customStatement('PRAGMA user_version = 11');
      await v11.close();

      final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

      // The drive survives untouched, and the table it never wrote to is
      // simply empty. No lap timing can be invented for it — its crossings
      // were never written down — so it uploads on exactly the terms it
      // always had.
      expect(await upgradedStore.samplesFor('from-v11'), hasLength(2));
      expect(await upgradedStore.nextPendingUpload(), isNotNull);
      expect(await upgradedStore.lapsFor('from-v11'), isEmpty);

      // …and the new table is usable, which is the part the migration had to
      // get right.
      await upgradedStore.openLap('from-v11', lapNumber: 0, startedAt: _at(0));
      expect(await upgradedStore.lapsFor('from-v11'), hasLength(1));
    });

    test('the next schema bump does NOT destroy a recorded session', () async {
      silenceMultiInstanceWarning();
      final File file = await temporaryDatabaseFile();

      final AppDatabase v3 = AppDatabase(NativeDatabase(file));
      final RecordingStore v3Store = DriftRecordingStore(v3);
      await v3Store.startRecording(
        id: 'survives',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: _at(0),
      );
      await v3Store.appendSamples('survives', <RecordedSample>[
        _sample(lapNumber: 0, second: 1),
        _sample(lapNumber: 1, second: 2),
      ]);
      await v3Store.finishRecording('survives', _at(600));
      await v3.close();

      final _NextSchemaDatabase upgraded = _NextSchemaDatabase(
        NativeDatabase(file),
      );
      addTearDown(upgraded.close);
      final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

      // This is the whole reason the migration names the cache tables it drops
      // instead of rebuilding everything: an unuploaded session exists nowhere
      // else, and a version bump must not be able to take it.
      final RecordedSession? survivor = await upgradedStore.recordingById(
        'survives',
      );
      expect(survivor, isNotNull);
      expect(survivor!.uploadState, RecordingUploadState.pending);
      expect(await upgradedStore.samplesFor('survives'), hasLength(2));
      expect(await upgradedStore.nextPendingUpload(), isNotNull);
    });

    test('timestamps keep their milliseconds', () async {
      await startOne();
      final DateTime moment = DateTime.utc(2026, 7, 26, 10, 0, 5, 123);
      await store.appendSamples('rec-1', <RecordedSample>[
        RecordedSample(
          lapNumber: 1,
          elapsedS: 5.123,
          lat: 39.235,
          lng: -77.968,
          recordedAt: moment,
        ),
      ]);

      final List<RecordedSample> back = await store.samplesFor('rec-1');

      expect(back.single.recordedAt, moment);
    });

    test('v15 rows stored as seconds are rescaled to milliseconds', () async {
      silenceMultiInstanceWarning();
      final File file = await temporaryDatabaseFile();

      final AppDatabase current = AppDatabase(NativeDatabase(file));
      final RecordingStore currentStore = DriftRecordingStore(current);
      await currentStore.startRecording(
        id: 'old',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: _at(0),
      );
      await currentStore.openLap('old', lapNumber: 0, startedAt: _at(0));
      await currentStore.appendSamples('old', <RecordedSample>[
        _sample(lapNumber: 0, second: 7),
      ]);
      // Put the file back the way v15 left it: whole seconds, old version.
      await _asWholeSeconds(current);
      for (final String sql in <String>[
        'UPDATE recorded_lap_rows SET started_at = started_at / 1000',
        'PRAGMA user_version = 15',
      ]) {
        await current.customStatement(sql);
      }
      await current.close();

      final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      final RecordingStore upgradedStore = DriftRecordingStore(upgraded);

      expect((await upgradedStore.recordingById('old'))!.startedAt, _at(0));
      expect((await upgradedStore.lapsFor('old')).single.startedAt, _at(0));
      expect((await upgradedStore.samplesFor('old')).single.recordedAt, _at(7));
    });
  });
}
