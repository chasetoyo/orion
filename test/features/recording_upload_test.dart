import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/features/lap_timer/application/recording_upload_controller.dart';
import 'package:orion/features/tracks/application/driving_line_backfill_controller.dart';
import 'package:orion/services/analytics/analytics_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/backfill_request.dart';
import 'package:orion/services/api/sessions_api.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_recording_store.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';
import 'package:orion/services/diagnostics/crash_reporter.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_reporting.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

DateTime at(int second) => DateTime.utc(2026, 7, 26, 10, 0, second);

RecordedSample sample({
  required int lapNumber,
  required int second,
  double elapsedS = 1,
  double lat = 39.235,
}) {
  return RecordedSample(
    lapNumber: lapNumber,
    elapsedS: elapsedS,
    lat: lat,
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

/// A driving line whose request never comes back.
class _StuckDrawing extends DrivingLineBackfillController {
  @override
  Future<bool> backfillFor({
    required RecordedSession recording,
    required List<RecordedSample> samples,
  }) => Completer<bool>().future;
}

void main() {
  late AppDatabase database;
  late RecordingStore store;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftRecordingStore(database);
    addTearDown(database.close);
  });

  ProviderContainer containerWith(
    ScriptedHttpService http, {
    List<Override> overrides = const <Override>[],
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        recordingStoreProvider.overrideWithValue(store),
        // An accepted upload now looks the track up, to see whether its
        // layout is still waiting for its first driving line.
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        httpServiceProvider.overrideWithValue(http),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> seedFinishedRecording({
    String id = 'rec-1',
    List<RecordedSample>? samples,
    SessionType sessionType = SessionType.circuit,
  }) async {
    await store.startRecording(
      id: id,
      trackConfigId: 'summit-point-club',
      sessionType: sessionType,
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

  group('BackfillRequest laps', () {
    /// A three-lap session driven to a stop mid-lap: out-lap, two timed laps,
    /// and an in-lap that never reached the line.
    List<RecordedLap> drivenLaps() {
      return <RecordedLap>[
        RecordedLap(
          lapNumber: 0,
          startedAt: at(0),
          endedAt: at(60),
          durationMs: 60000,
        ),
        RecordedLap(
          lapNumber: 1,
          startedAt: at(60),
          endedAt: at(150),
          durationMs: 90120,
        ),
        RecordedLap(
          lapNumber: 2,
          startedAt: at(150),
          endedAt: at(240),
          durationMs: 88420,
        ),
        RecordedLap(lapNumber: 3, startedAt: at(240)),
      ];
    }

    BackfillRequest requestWith(List<RecordedLap> laps) {
      return BackfillRequest(
        uploadId: 'rec-1',
        trackConfigId: 'config',
        sessionType: SessionType.circuit,
        startedAt: at(0),
        endedAt: at(300),
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
        laps: laps,
      );
    }

    List<Map<String, Object?>>? lapsIn(BackfillRequest request) {
      return (request.toJson()['laps'] as List<Object?>?)
          ?.cast<Map<String, Object?>>();
    }

    test('omits the array entirely when there are no laps', () {
      // The backward-compatible path, and the one every recording made before
      // the device kept its laps takes. An empty array is not the same thing.
      expect(
        requestWith(const <RecordedLap>[]).toJson().containsKey('laps'),
        isFalse,
      );
    });

    test('sends every lap, out-lap included', () {
      final List<Map<String, Object?>> laps = lapsIn(
        requestWith(drivenLaps()),
      )!;

      // Lap 0 is excluded from the server's analysis but still needs its
      // timing: any lap omitted falls back to sample-derived bounds, which is
      // the lossy path this exists to avoid.
      expect(laps.map((Map<String, Object?> l) => l['lap_number']), <int>[
        0,
        1,
        2,
        3,
      ]);
    });

    test('sends the measured duration, not a subtraction to redo', () {
      final List<Map<String, Object?>> laps = lapsIn(
        requestWith(drivenLaps()),
      )!;

      // 90120 ms, against 90 s between the two timestamps. The measured
      // interval wins: it survives a device clock that the absolute stamps do
      // not, and it is the number that was on the driver's phone.
      expect(laps[1]['duration_ms'], 90120);
      expect(laps[1]['started_at'], at(60).toIso8601String());
      expect(laps[1]['ended_at'], at(150).toIso8601String());
    });

    test('the in-lap carries no end and no duration', () {
      final Map<String, Object?> inLap = lapsIn(
        requestWith(drivenLaps()),
      )!.last;

      // The whole point of the field. The server reads an absent end as "never
      // crossed the line" and marks the lap `in`, which keeps a half-lap out
      // of the best-lap comparison.
      expect(inLap['lap_number'], 3);
      expect(inLap['started_at'], at(240).toIso8601String());
      expect(inLap.containsKey('ended_at'), isFalse);
      expect(inLap.containsKey('duration_ms'), isFalse);
    });

    test('orders the array by lap number whatever order it arrives in', () {
      final List<RecordedLap> shuffled = drivenLaps().reversed.toList();

      expect(
        lapsIn(requestWith(shuffled))!.map((Map<String, Object?> l) {
          return l['lap_number'];
        }),
        <int>[0, 1, 2, 3],
      );
    });

    // A rejected `laps` array rejects the whole upload, and the recording
    // lands in `failed` where nothing retries it. Every case below is a bug in
    // the recorder's bookkeeping, and the right answer to one is to send the
    // drive without its lap timing — degraded to what the server did before —
    // rather than to lose the drive.
    group('refuses to send an array the server would reject', () {
      void expectDowngraded(List<RecordedLap> laps) {
        expect(requestWith(laps).toJson().containsKey('laps'), isFalse);
      }

      test('an unclosed lap that is not the last', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(lapNumber: 0, startedAt: at(0)),
          RecordedLap(
            lapNumber: 1,
            startedAt: at(60),
            endedAt: at(150),
            durationMs: 90000,
          ),
        ]);
      });

      test('two unclosed laps', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(lapNumber: 0, startedAt: at(0)),
          RecordedLap(lapNumber: 1, startedAt: at(60)),
        ]);
      });

      test('the same lap number twice', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(
            lapNumber: 1,
            startedAt: at(0),
            endedAt: at(60),
            durationMs: 60000,
          ),
          RecordedLap(
            lapNumber: 1,
            startedAt: at(60),
            endedAt: at(150),
            durationMs: 90000,
          ),
        ]);
      });

      test('a negative lap number', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(
            lapNumber: -1,
            startedAt: at(0),
            endedAt: at(60),
            durationMs: 60000,
          ),
        ]);
      });

      test('an end before the start', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(
            lapNumber: 0,
            startedAt: at(60),
            endedAt: at(10),
            durationMs: 1000,
          ),
        ]);
      });

      test('a duration of zero', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(
            lapNumber: 0,
            startedAt: at(0),
            endedAt: at(60),
            durationMs: 0,
          ),
        ]);
      });

      test('a duration on a lap that never ended', () {
        expectDowngraded(<RecordedLap>[
          RecordedLap(lapNumber: 0, startedAt: at(0), durationMs: 60000),
        ]);
      });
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

    test('sends the lap timing the device recorded', () async {
      await seedFinishedRecording();
      await store.openLap('rec-1', lapNumber: 0, startedAt: at(0));
      await store.closeLap(
        'rec-1',
        lapNumber: 0,
        endedAt: at(60),
        durationMs: 60000,
      );
      await store.openLap('rec-1', lapNumber: 1, startedAt: at(60));
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      final Map<String, Object?> body =
          http.writes.single.body! as Map<String, Object?>;
      final List<Map<String, Object?>> laps = (body['laps']! as List<Object?>)
          .cast<Map<String, Object?>>();

      expect(laps, hasLength(2));
      expect(laps.first['duration_ms'], 60000);
      // Lap 1 was still running when the driver stopped, so it goes up
      // unclosed rather than being closed from its last sample — which is
      // what used to make an in-lap the session's best.
      expect(laps.last.containsKey('ended_at'), isFalse);
    });

    test('a recording with no stored laps uploads without the array', () async {
      // Recorded by a build that did not keep laps, and still waiting for
      // signal. It is not a failure and must not become one: the server falls
      // back to sample bounds, exactly as it always did.
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      final Map<String, Object?> body =
          http.writes.single.body! as Map<String, Object?>;
      expect(body.containsKey('laps'), isFalse);
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.uploaded,
      );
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

    test('a free drive has no laps and still uploads', () async {
      await seedFinishedRecording(
        sessionType: SessionType.freeDrive,
        samples: <RecordedSample>[sample(lapNumber: 0, second: 1)],
      );
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      final int uploaded = await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(uploaded, 1);
      expect(http.paths, hasLength(1));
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
        // Compressed, then plain: neither is taken.
        const ServerFailure(statusCode: 400),
        const ServerFailure(statusCode: 400),
      ]);
      final FakeAnalytics analytics = FakeAnalytics();
      final FakeCrashReporter crashes = FakeCrashReporter();
      final ProviderContainer container = containerWith(
        http,
        overrides: <Override>[
          analyticsProvider.overrideWithValue(analytics),
          crashReporterProvider.overrideWithValue(crashes),
        ],
      );

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      // A 400 will fail identically forever; retrying would only hide a bug.
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.failed,
      );
      expect(await store.nextPendingUpload(), isNull);
      // Stuck on the phone until someone looks, so someone is told.
      expect(crashes.reported, hasLength(1));
      expect(analytics.events.single.name, 'session_upload_failed');
    });

    test(
      'a rate limit, a server error, a 401 and a 403 all stay pending',
      () async {
        // 408 and 429 are 4xx but transient; a 401 means the session ended and
        // the recording should wait for the next sign-in rather than ask for a
        // tap, and a 403 is about the account. None is the recording's fault.
        for (final AppFailure failure in <AppFailure>[
          const ServerFailure(statusCode: 429),
          const ServerFailure(statusCode: 408),
          const ServerFailure(statusCode: 503),
          const UnauthorizedFailure(),
          const ForbiddenFailure(),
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

    test('is uploaded once accepted, not once the layout is drawn', () async {
      await seedFinishedRecording();
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[sessionJson()]),
        overrides: <Override>[
          drivingLineBackfillControllerProvider.overrideWith(_StuckDrawing.new),
        ],
      );
      final List<UploadProgress?> progress = <UploadProgress?>[];
      container.listen<UploadProgress?>(
        uploadProgressProvider,
        (UploadProgress? _, UploadProgress? next) => progress.add(next),
      );

      expect(
        await container
            .read(recordingUploadControllerProvider.notifier)
            .uploadPending(),
        1,
      );
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.uploaded,
      );
      expect(progress, <UploadProgress?>[
        (recordingId: 'rec-1', percent: 50),
        null,
      ]);
    });

    test('a server that cannot read gzip is sent plain JSON', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 400, serverMessage: 'invalid payload'),
        sessionJson(),
      ]);
      final ProviderContainer container = containerWith(http);

      await container
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();

      expect(http.gzipped, <bool>[true, false]);
      expect(
        (await store.recordingById('rec-1'))!.uploadState,
        RecordingUploadState.uploaded,
      );
    });

    test('a connection that drops is not sent again as plain JSON', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const TimeoutFailure(),
      ]);

      await containerWith(
        http,
      ).read(recordingUploadControllerProvider.notifier).uploadPending();

      expect(http.gzipped, <bool>[true]);
    });

    test('an explicit retry can rescue a parked recording', () async {
      await seedFinishedRecording();
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 400),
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
      expect(http.paths, hasLength(3));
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
          sample(lapNumber: 1, second: 45, lat: 39.24),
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
        expect(recording.endedAt, at(45));
        expect(await store.nextPendingUpload(), isNotNull);
      },
    );

    test('a recording left open and too short to keep is deleted', () async {
      await store.startRecording(
        id: 'short',
        trackConfigId: null,
        sessionType: SessionType.freeDrive,
        startedAt: at(0),
      );
      await store.appendSamples('short', <RecordedSample>[
        sample(lapNumber: 0, second: 1),
        sample(lapNumber: 0, second: 6, lat: 39.24),
      ]);
      final ProviderContainer container = containerWith(
        ScriptedHttpService(<Object?>[]),
      );

      await container
          .read(recordingUploadControllerProvider.notifier)
          .recoverInterrupted(now: at(600));

      expect(await store.recordingById('short'), isNull);
    });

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
        ScriptedHttpService(<Object?>[
          const ServerFailure(statusCode: 400),
          const ServerFailure(statusCode: 400),
        ]),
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
