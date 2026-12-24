import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/session_listing.dart';
import 'package:orion/features/sessions/application/session_removal_controller.dart';
import 'package:orion/features/sessions/application/session_sync_controller.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_recording_store.dart';
import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

StoredSession storedSession({required String id}) => StoredSession(
  id: id,
  userId: 'user-1',
  trackConfigId: 'summit-point-club',
  startedAt: DateTime.utc(2026, 5, 1, 10),
);

ProviderContainer _container({
  required List<Object?> script,
  required FakeSessionStore sessions,
  FakeRecordingStore? recordings,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(ScriptedHttpService(script)),
      sessionStoreProvider.overrideWithValue(sessions),
      recordingStoreProvider.overrideWithValue(
        recordings ?? FakeRecordingStore(),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a synced session is deleted on the server before locally', () async {
    // The ordering is the whole point, exactly as it is for unpairing a
    // device: a row that vanished locally while the account still held the
    // session would come straight back on the next sync, which reads as the
    // delete having quietly failed.
    final StoredSession session = storedSession(id: 'session-1');
    final FakeSessionStore sessions = FakeSessionStore(<StoredSession>[
      session,
    ]);
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(sessions),
        recordingStoreProvider.overrideWithValue(FakeRecordingStore()),
      ],
    );
    addTearDown(container.dispose);

    final bool removed = await container
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));

    expect(removed, isTrue);
    expect(http.paths, <String>['/api/v1/sessions/session-1']);
    expect(await sessions.sessionById('session-1'), isNull);
  });

  test('a delete moves the data version so live views refetch', () async {
    // Progress is fetched, not cached; this is the only thing that tells it
    // the deleted drive's figures are gone.
    final StoredSession session = storedSession(id: 'session-1');
    final ProviderContainer container = _container(
      script: <Object?>[null],
      sessions: FakeSessionStore(<StoredSession>[session]),
    );
    final int before = container.read(sessionDataVersionProvider);

    await container
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));

    expect(container.read(sessionDataVersionProvider), before + 1);
  });

  test(
    'deleting a personal best syncs to learn which session took it',
    () async {
      final StoredSession best = StoredSession(
        id: 'session-1',
        userId: 'user-1',
        trackConfigId: 'summit-point-club',
        isPersonalBest: true,
      );
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        null,
        sessionChangesJson(),
      ]);
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          httpServiceProvider.overrideWithValue(http),
          sessionStoreProvider.overrideWithValue(
            FakeSessionStore(<StoredSession>[best]),
          ),
          recordingStoreProvider.overrideWithValue(FakeRecordingStore()),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(sessionRemovalControllerProvider.notifier)
          .remove(SyncedSessionListing(session: best));
      await pumpEventQueue();

      expect(http.paths, <String>[
        '/api/v1/sessions/session-1',
        '/api/v1/sessions/changes',
      ]);
    },
  );

  test('a refused delete does not move the data version', () async {
    final StoredSession session = storedSession(id: 'session-1');
    final ProviderContainer container = _container(
      script: <Object?>[const ServerFailure(statusCode: 500)],
      sessions: FakeSessionStore(<StoredSession>[session]),
    );
    final int before = container.read(sessionDataVersionProvider);

    await container
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));

    expect(container.read(sessionDataVersionProvider), before);
  });

  test('a refused delete leaves the session exactly where it was', () async {
    final StoredSession session = storedSession(id: 'session-1');
    final FakeSessionStore sessions = FakeSessionStore(<StoredSession>[
      session,
    ]);
    final ProviderContainer container = _container(
      script: <Object?>[const ServerFailure(statusCode: 500)],
      sessions: sessions,
    );

    final bool removed = await container
        .read(sessionRemovalControllerProvider.notifier)
        .remove(SyncedSessionListing(session: session));

    expect(removed, isFalse);
    expect(await sessions.sessionById('session-1'), isNotNull);
    expect(container.read(sessionRemovalControllerProvider), isA<AppFailure>());
  });

  test('a pending recording is discarded without asking the server', () async {
    // It was never uploaded, so there is nothing to ask about — and spending a
    // request on a session id the server has never seen would 404.
    final FakeRecordingStore recordings = FakeRecordingStore();
    await recordings.startRecording(
      id: 'local-1',
      trackConfigId: 'summit-point-club',
      sessionType: SessionType.circuit,
      startedAt: DateTime.utc(2026, 5),
    );
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
        recordingStoreProvider.overrideWithValue(recordings),
      ],
    );
    addTearDown(container.dispose);

    final RecordedSession recording = (await recordings.recordingById(
      'local-1',
    ))!;
    final bool removed = await container
        .read(sessionRemovalControllerProvider.notifier)
        .remove(PendingSessionListing(recording: recording));

    expect(removed, isTrue);
    expect(http.paths, isEmpty);
    expect(await recordings.recordingById('local-1'), isNull);
  });
}
