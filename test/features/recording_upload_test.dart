import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/features/lap_timer/application/recording_upload_controller.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/backfill_request.dart';
import 'package:orion/services/api/sessions_api.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_recording_store.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

DateTime at(int second) => DateTime.utc(2026, 7, 26, 10, 0, second);

RecordedSample sample({
  required int lapNumber,
  required int second,
  double elapsedS = 1,
}) {
  return RecordedSample(
    lapNumber: lapNumber,
    elapsedS: elapsedS,
    lat: 39.235,
    lng: -77.968,
    speedMph: 80,
    recordedAt: at(second),
  );
}

/// What the server sends back from a successful backfill: a bare session.
Map<String, Object?> sessionJson({String id = 'server-session-1'}) {
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'track_config_id': 'summit-point-club',
    'status': 'historical',
    'started_at': at(0).toIso8601String(),
    'ended_at': at(600).toIso8601String(),
    'created_at': at(600).toIso8601String(),
    'updated_at': at(600).toIso8601String(),
  };
}

void main() {
  late AppDatabase database;
  late RecordingStore store;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftRecordingStore(database);
    addTearDown(database.close);
  });

  ProviderContainer containerWith(ScriptedHttpService http) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        recordingStoreProvider.overrideWithValue(store),
        // An accepted upload now looks the track up, to see whether its
        // layout is still waiting for its first driving line.
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        httpServiceProvider.overrideWithValue(http),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> seedFinishedRecording({
    String id = 'rec-1',
    List<RecordedSample>? samples,
  }) async {
    await store.startRecording(
      id: id,
      trackConfigId: 'summit-point-club',
      sessionType: SessionType.circuit,
      startedAt: at(0),
    );
    await store.appendSamples(
      id,
      samples ??
          <RecordedSample>[
            sample(lapNumber: 0, second: 1),
            sample(lapNumber: 1, second: 2, elapsedS: 2),
          ],
    );
    await store.finishRecording(id, at(600));
  }

  group('BackfillRequest', () {
    test('always names the discipline, even for a trackless session', () {
      final BackfillRequest request = BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: null,
        sessionType: SessionType.freeDrive,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 10)],
      );

      final Map<String, Object?> json = request.toJson();

      // Unconditional, unlike track_config_id beside it: Perseus 400s a
      // backfill with no session_type, and a 400 on upload is a drive the
      // driver cannot rescue.
      expect(json['session_type'], 'free_drive');
      expect(json.containsKey('track_config_id'), isFalse);
    });

    test('carries the recording\'s own type through fromRecording', () {
      final BackfillRequest request = BackfillRequest.fromRecording(
        recording: RecordedSession(
          id: 'rec-1',
          sessionType: SessionType.hillClimb,
          startedAt: at(0),
          uploadState: RecordingUploadState.pending,
          createdAt: at(0),
        ),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 10)],
        endedAt: at(600),
      );

      expect(request.toJson()['session_type'], 'hill_climb');
    });

    test('sorts samples ascending by recorded time', () {
      final BackfillRequest request = BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: 'config',
        sessionType: SessionType.circuit,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[
          sample(lapNumber: 1, second: 30),
          sample(lapNumber: 0, second: 10),
          sample(lapNumber: 1, second: 20),
        ],
      );

      final List<Object?> samples =
          request.toJson()['samples']! as List<Object?>;

      // The server derives lap bounds from recorded_at now, so this is a
      // guard for older deployments rather than the load-bearing thing it
      // once was — an unsorted payload used to yield wrong durations silently.
      expect(
        samples.cast<Map<String, Object?>>().map(
          (Map<String, Object?> s) => s['recorded_at'],
        ),
        <String>[
          at(10).toIso8601String(),
          at(20).toIso8601String(),
          at(30).toIso8601String(),
        ],
      );
    });

    test('never emits an elapsed_s of exactly zero', () {
      final BackfillRequest request = BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: 'config',
        sessionType: SessionType.circuit,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1, elapsedS: 0)],
      );

      final List<Object?> samples =
          request.toJson()['samples']! as List<Object?>;
      final double elapsed =
          (samples.single as Map<String, Object?>)['elapsed_s']! as double;

      // Older servers tagged elapsed_s binding:"required", and Go reads a
      // required numeric zero as absent — one such sample failed the whole
      // upload with an opaque 400.
      expect(elapsed, greaterThan(0));
    });

    test('carries the out-lap as lap 0', () {
      final BackfillRequest request = BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: 'config',
        sessionType: SessionType.circuit,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[
          sample(lapNumber: 0, second: 1),
          sample(lapNumber: 1, second: 2),
        ],
      );

      final List<Object?> samples =
          request.toJson()['samples']! as List<Object?>;
      expect(
        samples.cast<Map<String, Object?>>().map(
          (Map<String, Object?> s) => s['lap_number'],
        ),
        <int>[0, 1],
      );
    });

    test('omits a null track config rather than sending null', () {
      final BackfillRequest request = BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: null,
        sessionType: SessionType.circuit,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
      );

      expect(request.toJson().containsKey('track_config_id'), isFalse);
    });
  });

  group('uploading', () {
    test('a success marks the recording but keeps it', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.paths, <String>['/api/v1/sessions/backfill']);

      // Deleting here would leave the session existing nowhere until a sync
      // brought the server's copy down. It waits to be reaped instead.
      final RecordedSession recording = (await store.recordingById('rec-1'))!;
      expect(recording.uploadState, RecordingUploadState.uploaded);
      expect(recording.remoteSessionId, 'server-session-1');
      expect(await store.nextPendingUpload(), isNull);
    });

    test('a session with no completed lap is dropped, not uploaded', () async {
      // Every number this app produces is a lap time, so a drive that never
      // crossed the line has nothing to score and nothing a summary could
      // show. Sending it would put a permanently empty row in the history.
      await seedFinishedRecording(
        samples: <RecordedSample>[
          sample(lapNumber: 0, second: 1),
          sample(lapNumber: 0, second: 2, elapsedS: 2),
        ],
      );
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerWith(http);

      final int uploaded = await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      // No request at all — the check is local, so this works with no signal,
      // which is where a session ends.
      expect(http.paths, isEmpty);
      expect(await store.recordingById('rec-1'), isNull);
      // Not counted: nothing reached the server, so there is no reason for the
      // scheduler to follow this with a session sync.
      expect(uploaded, 0);
    });

    test('a lapless recording does not block the ones behind it', () async {
      await seedFinishedRecording(
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
      );
      await seedFinishedRecording(id: 'rec-2');
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      final int uploaded = await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(uploaded, 1);
      expect(await store.recordingById('rec-1'), isNull);
      expect(
        (await store.recordingById('rec-2'))!.uploadState,
        RecordingUploadState.uploaded,
      );
    });

    test('retrying a lapless recording drops it instead', () async {
      // The retry path is reached from the pending sheet, so it has to reach
      // the same answer as the automatic one rather than sending what the
      // sweep refused.
      await seedFinishedRecording(
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
      );
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .retry('rec-1');

      expect(http.paths, isEmpty);
      expect(await store.recordingById('rec-1'), isNull);
    });

    test('reaping clears recordings the server already has', () async {
      await seedFinishedRecording();
      await seedFinishedRecording(id: 'rec-2');
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
        sessionJson(id: 'server-session-2'),
      ]);
      final ProviderContainer container = containerWith(http);
      final RecordingUploadController controller = container.read(
        recordingUploadControllerProvider.notifier,
      );

      await controller.uploadPending();
      await controller.reapUploaded();

      expect(await store.recordingById('rec-1'), isNull);
      expect(await store.recordingById('rec-2'), isNull);
      expect(await store.samplesFor('rec-1'), isEmpty);
    });

    test('reaping leaves anything still waiting alone', () async {
      await seedFinishedRecording();
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[]),
      );

      await container
          .read(recordingUploadControllerProvider.notifier)
          .reapUploaded();

      expect(await store.recordingById('rec-1'), isNotNull);
    });

    test('asks for a longer timeout than the client default', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.timeouts.single, SessionsApi.backfillTimeout);
      expect(
        http.timeouts.single!.inSeconds,
        greaterThan(60),
        reason: 'the server inserts every sample inside this request',
      );
    });

    test('uploads several pending recordings in turn', () async {
      await seedFinishedRecording(id: 'first');
      await seedFinishedRecording(id: 'second');
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(id: 'server-1'),
        sessionJson(id: 'server-2'),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.paths, hasLength(2));
      expect(await store.nextPendingUpload(), isNull);
    });

    test('a recording with no samples is dropped without a request', () async {
      await store.startRecording(
        id: 'empty',
        trackConfigId: 'config',
        sessionType: SessionType.circuit,
        startedAt: at(0),
      );
      await store.finishRecording('empty', at(10));
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.paths, isEmpty);
      expect(await store.recordingById('empty'), isNull);
    });
  });

  group('failure handling', () {
    test(
      'a network failure leaves the recording pending for a retry',
      () async {
        await seedFinishedRecording();
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          const NetworkFailure(),
        ]);
        final ProviderContainer container = containerWith(http);

        await container
            .read(recordingUploadControllerProvider.notifier)
            .uploadPending();

        final RecordedSession recording = (await store.recordingById('rec-1'))!;
        expect(recording.uploadState, RecordingUploadState.pending);
        expect(await store.nextPendingUpload(), isNotNull);
      },
    );

    test('a timeout stays pending and is retried on its own', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const TimeoutFailure(),
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);
      final RecordingUploadController controller = container.read(
        recordingUploadControllerProvider.notifier,
      );

      await controller.uploadPending();

      // A slow success and a lost request still look identical from here, but
      // the upload id makes that harmless: the server recognises the repeat
      // and hands back the session it already created, so no human is needed.
      final RecordedSession recording = (await store.recordingById('rec-1'))!;
      expect(recording.uploadState, RecordingUploadState.pending);
      expect(await store.nextPendingUpload(), isNotNull);

      await controller.uploadPending();

      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.uploaded,
      );
      expect(http.paths, hasLength(2));
    });

    test('a rejected payload is parked rather than retried forever', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 400),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      // A 400 will fail identically forever; retrying would only hide a bug.
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.failed,
      );
      expect(await store.nextPendingUpload(), isNull);
    });

    test('a rate limit, a server error and a 401 all stay pending', () async {
      // 408 and 429 are 4xx but transient; a 401 means the session ended and
      // the recording should wait for the next sign-in rather than ask for a
      // tap. None of the three is the caller's fault.
      for (final AppFailure failure in <AppFailure>[
        const ServerFailure(statusCode: 429),
        const ServerFailure(statusCode: 408),
        const ServerFailure(statusCode: 503),
        const UnauthorizedFailure(),
      ]) {
        final String id = 'rec-${failure.hashCode}';
        await seedFinishedRecording(id: id);
        final ProviderContainer container = containerWith(
          ScriptedHttpService(<Object?>[failure]),
        );

        await container
            .read(recordingUploadControllerProvider.notifier)
            .uploadPending();

        expect(
          (await store.recordingById(id))!.uploadState,
          RecordingUploadState.pending,
          reason: '$failure should be retried, not parked',
        );
        await store.deleteRecording(id);
      }
    });

    test(
      'a failure stops the queue rather than hammering a dead network',
      () async {
        await seedFinishedRecording(id: 'first');
        await seedFinishedRecording(id: 'second');
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          const NetworkFailure(),
        ]);
        final ProviderContainer container = containerWith(http);

        await container
            .read(recordingUploadControllerProvider.notifier)
            .uploadPending();

        expect(http.paths, hasLength(1));
      },
    );

    test('an explicit retry can rescue a parked recording', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 400),
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);
      final RecordingUploadController controller = container.read(
        recordingUploadControllerProvider.notifier,
      );

      await controller.uploadPending();
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.failed,
      );

      // Automatic attempts skip a parked recording; asking is the way out.
      await controller.retry('rec-1');

      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.uploaded,
      );
      expect(http.paths, hasLength(2));
    });

    test('the request carries the recording id as its upload id', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      // This is what makes a retry safe rather than duplicating the drive.
      final Map<String, Object?> body =
          http.writes.single.body! as Map<String, Object?>;
      expect(body['upload_id'], 'rec-1');
    });

    test('discarding removes a recording the user gave up on', () async {
      await seedFinishedRecording();
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[]),
      );

      await container
          .read(recordingUploadControllerProvider.notifier)
          .discard('rec-1');

      expect(await store.recordingById('rec-1'), isNull);
    });
  });

  group('crash recovery', () {
    test(
      'a recording left open is closed as of its last sample, not now',
      () async {
        await store.startRecording(
          id: 'crashed',
          trackConfigId: 'config',
          sessionType: SessionType.circuit,
          startedAt: at(0),
        );
        await store.appendSamples('crashed', <RecordedSample>[
          sample(lapNumber: 1, second: 5),
        ]);
        final ProviderContainer container = containerWith(
          ScriptedHttpService(<Object?>[]),
        );

        expect(await store.nextPendingUpload(), isNull);

        // The app relaunched long after the crash — none of that gap belongs
        // to the drive.
        await container
            .read(recordingUploadControllerProvider.notifier)
            .recoverInterrupted(now: at(600));

        final RecordedSession recording = (await store.recordingById(
          'crashed',
        ))!;
        expect(recording.uploadState, RecordingUploadState.pending);
        expect(recording.endedAt, at(5));
        expect(await store.nextPendingUpload(), isNotNull);
      },
    );

    test(
      'a recording left open with no samples at all falls back to now',
      () async {
        await store.startRecording(
          id: 'crashed-empty',
          trackConfigId: 'config',
          sessionType: SessionType.circuit,
          startedAt: at(0),
        );
        final ProviderContainer container = containerWith(
          ScriptedHttpService(<Object?>[]),
        );

        await container
            .read(recordingUploadControllerProvider.notifier)
            .recoverInterrupted(now: at(600));

        final RecordedSession recording = (await store.recordingById(
          'crashed-empty',
        ))!;
        expect(recording.endedAt, at(600));
      },
    );

    test(
      'an upload the app was killed inside is sent on the next launch',
      () async {
        // A session's payload is large and a paddock connection is slow, so the
        // in-flight window is minutes wide — and it lands exactly when a driver
        // puts the phone in a pocket. The row is left claiming a request that
        // died with the process: nothing retries `uploading`, and the sheet
        // offers no way out of it either, so this drive used to sit at
        // "uploading" until the app was reinstalled.
        await seedFinishedRecording(id: 'rec-killed');
        await store.setUploadState(
          'rec-killed',
          RecordingUploadState.uploading,
        );
        expect(await store.nextPendingUpload(), isNull, reason: 'stranded');

        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          sessionJson(),
        ]);
        final ProviderContainer container = containerWith(http);
        final RecordingUploadController controller = container.read(
          recordingUploadControllerProvider.notifier,
        );

        await controller.recoverInterrupted(now: at(600));
        expect(await controller.uploadPending(), 1);

        final RecordedSession recording = (await store.recordingById(
          'rec-killed',
        ))!;
        expect(recording.uploadState, RecordingUploadState.uploaded);
        expect(recording.remoteSessionId, 'server-session-1');
        // The end time the drive actually had. Reclaiming an upload must not
        // re-close a recording that was closed properly before it started.
        expect(recording.endedAt, at(600));
      },
    );

    test('a reclaimed upload cannot become a second session', () async {
      // What makes the reclaim safe rather than lucky: the payload carries the
      // recording's own id, so a body the server already accepted before the
      // process died comes back as the session it already made.
      await seedFinishedRecording(id: 'rec-killed');
      await store.setUploadState('rec-killed', RecordingUploadState.uploading);

      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);
      final RecordingUploadController controller = container.read(
        recordingUploadControllerProvider.notifier,
      );

      await controller.recoverInterrupted(now: at(600));
      await controller.uploadPending();

      final Map<String, Object?> body =
          http.writes.single.body! as Map<String, Object?>;
      expect(body['upload_id'], 'rec-killed');
    });

    test('a recording the server refused is left for a human', () async {
      // The reclaim is for a state no process outlived, not for one the server
      // put the row in. A 400 means re-sending fails identically forever, and
      // quietly retrying it on every launch would spend a paddock connection
      // on a request that cannot succeed.
      await seedFinishedRecording(id: 'rec-refused');
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[const ServerFailure(statusCode: 400)]),
      );
      final RecordingUploadController controller = container.read(
        recordingUploadControllerProvider.notifier,
      );

      await controller.uploadPending();
      expect(
        (await store.recordingById('rec-refused'))!.uploadState,
        RecordingUploadState.failed,
      );

      await controller.recoverInterrupted(now: at(700));

      expect(
        (await store.recordingById('rec-refused'))!.uploadState,
        RecordingUploadState.failed,
      );
    });
  });
}
