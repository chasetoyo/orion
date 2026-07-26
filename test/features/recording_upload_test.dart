import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/features/lap_timer/application/recording_upload_controller.dart';
import 'package:raceline/services/api/models/backfill_request.dart';
import 'package:raceline/services/api/sessions_api.dart';
import 'package:raceline/services/database/database_providers.dart';
import 'package:raceline/services/database/drift/app_database.dart';
import 'package:raceline/services/database/drift/drift_recording_store.dart';
import 'package:raceline/services/database/recorded_session.dart';
import 'package:raceline/services/database/recording_store.dart';
import 'package:raceline/services/http/http_providers.dart';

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
    test('sorts samples ascending by recorded time', () {
      final BackfillRequest request = BackfillRequest(
        trackConfigId: 'config',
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

      // The server reads each lap's start from the first entry carrying that
      // lap number, so order here decides every duration_ms.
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
        trackConfigId: 'config',
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1, elapsedS: 0)],
      );

      final List<Object?> samples =
          request.toJson()['samples']! as List<Object?>;
      final double elapsed =
          (samples.single as Map<String, Object?>)['elapsed_s']! as double;

      // Go's binding:"required" on a float64 treats zero as absent and fails
      // the entire upload with an opaque 400.
      expect(elapsed, greaterThan(0));
    });

    test('carries the out-lap as lap 0', () {
      final BackfillRequest request = BackfillRequest(
        trackConfigId: 'config',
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
        trackConfigId: null,
        startedAt: at(0),
        endedAt: at(600),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
      );

      expect(request.toJson().containsKey('track_config_id'), isFalse);
    });
  });

  group('uploading', () {
    test('a success deletes the local recording', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.paths, <String>['/api/v1/sessions/backfill']);
      expect(await store.recordingById('rec-1'), isNull);
      expect(await store.samplesFor('rec-1'), isEmpty);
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

    test(
      'a timeout leaves it failed, not pending, and does not re-post',
      () async {
        await seedFinishedRecording();
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          const TimeoutFailure(),
        ]);
        final ProviderContainer container = containerWith(http);

        await container
            .read(recordingUploadControllerProvider.notifier)
            .uploadPending();

        // The server does its work before responding, so a slow success and a
        // lost request look identical from here — and backfill has no
        // idempotency key, so retrying is how one drive becomes two sessions.
        final RecordedSession recording = (await store.recordingById('rec-1'))!;
        expect(recording.uploadState, RecordingUploadState.failed);
        expect(await store.nextPendingUpload(), isNull);
        expect(http.paths, hasLength(1));
      },
    );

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

    test('an explicit retry can rescue an ambiguous failure', () async {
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
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.failed,
      );

      // The user asked, having decided a duplicate is the lesser risk.
      await controller.retry('rec-1');

      expect(await store.recordingById('rec-1'), isNull);
      expect(http.paths, hasLength(2));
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
    test('a recording left open is closed and becomes uploadable', () async {
      await store.startRecording(
        id: 'crashed',
        trackConfigId: 'config',
        startedAt: at(0),
      );
      await store.appendSamples('crashed', <RecordedSample>[
        sample(lapNumber: 1, second: 5),
      ]);
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[]),
      );

      expect(await store.nextPendingUpload(), isNull);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .recoverInterrupted(now: at(600));

      final RecordedSession recording = (await store.recordingById('crashed'))!;
      expect(recording.uploadState, RecordingUploadState.pending);
      expect(recording.endedAt, at(600));
      expect(await store.nextPendingUpload(), isNotNull);
    });
  });
}
