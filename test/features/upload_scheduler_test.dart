import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/devices/application/device_cache.dart';
import 'package:orion/features/devices/application/devices_controller.dart';
import 'package:orion/features/devices/application/pending_device_op.dart';
import 'package:orion/features/shell/application/upload_scheduler.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/connectivity/connectivity_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_connectivity_service.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import 'devices_controller_test.dart' show deviceJson;

DateTime at(int second) => DateTime.utc(2026, 7, 28, 10, 0, second);

RecordedSample sample(int second) => RecordedSample(
  lapNumber: 1,
  elapsedS: second.toDouble(),
  lat: 39.235,
  lng: -77.968,
  speedMph: 80,
  recordedAt: at(second),
);

/// A backfill response, followed by the empty change-feed page a sync fetches.
List<Object?> uploadThenSync() => <Object?>[
  <String, Object?>{
    'id': 'server-session-1',
    'user_id': 'user-1',
    'status': 'historical',
    'started_at': at(0).toIso8601String(),
    'ended_at': at(600).toIso8601String(),
  },
  <String, Object?>{
    'sessions': <Object?>[],
    'deleted': <Object?>[],
    'next_since': at(601).toIso8601String(),
    'has_more': false,
  },
];

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

void main() {
  // The scheduler registers a WidgetsBindingObserver, so the binding has to
  // exist even though these are provider tests with no widget tree.
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeRecordingStore recordings;
  late FakeConnectivityService connectivity;

  setUp(() {
    recordings = FakeRecordingStore();
    connectivity = FakeConnectivityService();
    addTearDown(connectivity.dispose);
  });

  ProviderContainer containerWith(
    ScriptedHttpService http, {
    AuthUser? user = _user,
    Duration cooldown = Duration.zero,
    Duration? retryDelay,
    bool knowsDevices = true,
  }) {
    final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
    if (knowsDevices) {
      unawaited(
        DeviceCache(prefs).write(
          devices: <ApiDevice>[ApiDevice.fromJson(deviceJson(type: 1))],
          pending: const <PendingDeviceOp>[],
        ),
      );
    }
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        recordingStoreProvider.overrideWithValue(recordings),
        // An accepted upload now looks the track up, to see whether its
        // layout is still waiting for its first driving line.
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(const <Never>[]),
        ),
        connectivityServiceProvider.overrideWithValue(connectivity),
        authServiceProvider.overrideWithValue(
          FakeAuthService(initialUser: user),
        ),
        httpServiceProvider.overrideWithValue(http),
        keyValueStoreProvider.overrideWithValue(prefs),
        uploadCooldownProvider.overrideWithValue(cooldown),
        if (retryDelay != null)
          uploadRetryDelayProvider.overrideWithValue(retryDelay),
      ],
    );
    addTearDown(container.dispose);

    // Mimics HomeShell's `ref.watch`. A bare `read` would not do: the
    // scheduler is auto-disposing, so with no lasting listener it would be
    // torn down — connectivity subscription and all — the moment the read
    // returned.
    container.listen<void>(
      uploadSchedulerProvider,
      (void previous, void next) {},
    );
    return container;
  }

  Future<void> seedPending({String id = 'rec-1'}) async {
    await recordings.startRecording(
      id: id,
      trackConfigId: 'summit-point-club',
      sessionType: SessionType.circuit,
      startedAt: at(0),
    );
    await recordings.appendSamples(id, <RecordedSample>[sample(1)]);
    await recordings.finishRecording(id, at(600));
  }

  test('devices a sign-out cleared come back by themselves', () async {
    final ScriptedHttpService http = ScriptedHttpService(
      <Object?>[],
      routes: <String, Object?>{
        ApiEndpoints.devices: <Object?>[deviceJson()],
      },
    );
    final ProviderContainer container = containerWith(
      http,
      knowsDevices: false,
    );
    await pumpEventQueue();

    expect(container.read(devicesControllerProvider).devices, hasLength(1));
    expect(
      container.read(pairedObdAdapterProvider),
      deviceJson()['mac_address'],
    );

    await container.read(uploadSchedulerProvider.notifier).uploadNow();
    expect(http.paths, hasLength(1), reason: 'once is enough');
  });

  test(
    'a recording queued before start-up is uploaded on first build',
    () async {
      await seedPending();
      final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
      containerWith(http);
      await pumpEventQueue();

      expect(await recordings.recordingById('rec-1'), isNull);
    },
  );

  test('regaining a network uploads what was waiting', () async {
    final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
    containerWith(http);
    await pumpEventQueue();

    // Queued only after start-up, so the catch-up pass found nothing.
    await seedPending();
    connectivity.goOnline();
    await pumpEventQueue();

    expect(await recordings.recordingById('rec-1'), isNull);
  });

  test('losing a network uploads nothing', () async {
    await seedPending();
    // Only a backfill is scripted; a second request would throw.
    final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
    containerWith(http);
    await pumpEventQueue();

    await seedPending(id: 'rec-2');
    connectivity.goOffline();
    await pumpEventQueue();

    // Still waiting: going offline is not a reason to try.
    expect(await recordings.recordingById('rec-2'), isNotNull);
  });

  test('an automatic trigger inside the cooldown is dropped', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    containerWith(http, cooldown: const Duration(minutes: 1));
    await pumpEventQueue();

    // The start-up pass marks the clock even though it can't be blocked, so
    // connectivity edges arriving right behind it are inside the cooldown.
    await seedPending();
    connectivity.goOnline();
    await pumpEventQueue();
    connectivity.goOnline();
    await pumpEventQueue();

    // Nothing was scripted, so any attempt at all would have thrown.
    expect(await recordings.recordingById('rec-1'), isNotNull);
  });

  test('an explicit request bypasses the cooldown', () async {
    final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
    final ProviderContainer container = containerWith(http);
    await pumpEventQueue();

    await seedPending();
    await container.read(uploadSchedulerProvider.notifier).uploadNow();

    expect(await recordings.recordingById('rec-1'), isNull);
  });

  test('nothing is attempted while signed out', () async {
    await seedPending();
    // Empty script: any request would throw rather than fail quietly.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = containerWith(http, user: null);
    await pumpEventQueue();
    await container.read(uploadSchedulerProvider.notifier).uploadNow();

    expect(await recordings.recordingById('rec-1'), isNotNull);
  });

  test('a failed upload does not trigger a session sync', () async {
    await seedPending();
    // One entry only: a sync afterwards would exhaust the script and throw.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
    ]);
    containerWith(http);
    await pumpEventQueue();

    expect(http.paths, hasLength(1));
    expect(
      (await recordings.recordingById('rec-1'))!.uploadState,
      RecordingUploadState.pending,
    );
  });

  test(
    'an uploaded recording is reaped once the sync brings it back',
    () async {
      await seedPending();
      final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
      containerWith(http);
      await pumpEventQueue();

      // Upload, then sync, then reap — the local copy only goes once the
      // server's own row is on the device, so the card never blinks out.
      expect(http.paths, <String>[
        '/api/v1/sessions/backfill',
        '/api/v1/sessions/changes',
      ]);
      expect(await recordings.recordingById('rec-1'), isNull);
    },
  );

  test('a failed sync keeps the uploaded recording for the next one', () async {
    await seedPending();
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      <String, Object?>{
        'id': 'server-session-1',
        'user_id': 'user-1',
        'status': 'historical',
        'started_at': at(0).toIso8601String(),
        'ended_at': at(600).toIso8601String(),
      },
      const NetworkFailure(),
    ]);
    containerWith(http);
    await pumpEventQueue();

    // The server has it, but this device doesn't yet — reaping now would
    // leave nothing on screen at all.
    final RecordedSession? recording = await recordings.recordingById('rec-1');
    expect(recording, isNotNull);
    expect(recording!.uploadState, RecordingUploadState.uploaded);
  });

  Future<void> waitForRetry() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await pumpEventQueue();
  }

  test('a failed upload is tried again without anyone asking', () async {
    await seedPending();
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const TimeoutFailure(),
      ...uploadThenSync(),
    ]);
    containerWith(http, retryDelay: const Duration(milliseconds: 20));
    await pumpEventQueue();
    expect(http.paths, hasLength(1));

    await waitForRetry();
    expect(await recordings.recordingById('rec-1'), isNull);
  });

  test('a network back inside the cooldown is not forgotten', () async {
    final ScriptedHttpService http = ScriptedHttpService(uploadThenSync());
    containerWith(
      http,
      cooldown: const Duration(milliseconds: 40),
      retryDelay: const Duration(milliseconds: 50),
    );
    await pumpEventQueue();

    await seedPending();
    connectivity.goOnline();
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await pumpEventQueue();

    expect(await recordings.recordingById('rec-1'), isNull);
  });

  test('a failed sync is finished off without uploading again', () async {
    await seedPending();
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      uploadThenSync().first,
      const NetworkFailure(),
      uploadThenSync().last,
    ]);
    containerWith(http, retryDelay: const Duration(milliseconds: 20));
    await pumpEventQueue();
    await waitForRetry();

    expect(http.paths, <String>[
      '/api/v1/sessions/backfill',
      '/api/v1/sessions/changes',
      '/api/v1/sessions/changes',
    ]);
    expect(await recordings.recordingById('rec-1'), isNull);
  });

  test('pulling again and again uploads once', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
      const NetworkFailure(),
    ]);
    final ProviderContainer container = containerWith(http);
    await pumpEventQueue();
    await seedPending();
    final UploadScheduler scheduler = container.read(
      uploadSchedulerProvider.notifier,
    );

    await scheduler.uploadOnPull();
    await scheduler.uploadOnPull();
    expect(http.paths, hasLength(1));
  });

  test('a queued pairing is tried again without anyone asking', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const ServerFailure(statusCode: 429),
      deviceJson(),
    ]);
    final ProviderContainer container = containerWith(
      http,
      retryDelay: const Duration(milliseconds: 20),
    );
    await pumpEventQueue();
    await container
        .read(devicesControllerProvider.notifier)
        .addPaired(
          ApiDevice(
            id: newLocalDeviceId(),
            deviceType: ApiDeviceType.raceBoxMini,
            deviceName: 'RaceBox',
            hardwareId: '11:22:33:44:55:66',
          ),
        );

    await container.read(uploadSchedulerProvider.notifier).uploadNow();
    expect(container.read(devicesControllerProvider).pending, hasLength(1));

    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(container.read(devicesControllerProvider).pending, isEmpty);
    expect(http.paths, hasLength(2));
  });
}
