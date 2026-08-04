import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/tracks/application/track_sessions.dart';
import 'package:orion/features/tracks/application/tracks_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';

import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

StoredSession _session({
  required String id,
  required String configId,
  required int day,
}) {
  return StoredSession(
    id: id,
    userId: 'user-1',
    trackConfigId: configId,
    startedAt: DateTime.utc(2026, 5, day, 10),
  );
}

ProviderContainer _container({
  required List<StoredTrack> tracks,
  required List<StoredSession> sessions,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(FakeTrackStore(tracks)),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(sessions)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// A track carrying two layouts, which is the case the matching rule exists
/// for.
StoredTrack _twoLayoutTrack() => storedTrack(
  id: 'summit-point',
  name: 'Summit Point',
  configs: const <StoredTrackConfig>[
    StoredTrackConfig(
      id: 'main',
      trackId: 'summit-point',
      name: 'Main',
      isDefault: true,
      official: true,
    ),
    StoredTrackConfig(
      id: 'shenandoah',
      trackId: 'summit-point',
      name: 'Shen',
      isDefault: false,
      official: true,
    ),
  ],
);

/// Both sources the derived list reads are asynchronous — the track comes from
/// a future, the sessions from a stream — so a bare read lands before either
/// has produced anything and always looks empty.
///
/// The listener is not optional. These are autoDispose, and `read` alone
/// leaves them unlistened, so the chain is torn down mid-flight and the future
/// never completes — the same trap the device sweep tests hit. A screen always
/// holds a subscription; the test has to as well.
Future<void> _settle(ProviderContainer container, String trackId) async {
  container.listen<List<StoredSession>>(
    sessionsForTrackProvider(trackId),
    (List<StoredSession>? previous, List<StoredSession> next) {},
    fireImmediately: true,
  );
  await container.read(trackByIdProvider(trackId).future);
  await container.read(sessionStoreProvider).watchSessions().first;
  // Both arrivals schedule a recompute of the derived list rather than
  // performing one inline.
  await pumpEventQueue();
}

void main() {
  test('sessions are matched through the track own layouts', () async {
    // Matched on config, not track: a session belongs to a layout, and a lap
    // time from the club course says nothing about the full circuit.
    final ProviderContainer container = _container(
      tracks: <StoredTrack>[_twoLayoutTrack()],
      sessions: <StoredSession>[
        _session(id: 'here-1', configId: 'main', day: 1),
        _session(id: 'here-2', configId: 'shenandoah', day: 2),
        _session(id: 'elsewhere', configId: 'watkins-glen-full', day: 3),
      ],
    );
    await _settle(container, 'summit-point');

    final List<StoredSession> found = container.read(
      sessionsForTrackProvider('summit-point'),
    );

    expect(found.map((StoredSession s) => s.id), <String>['here-2', 'here-1']);
  });

  test('newest first, and a session with no start time sorts last', () async {
    final ProviderContainer container = _container(
      tracks: <StoredTrack>[_twoLayoutTrack()],
      sessions: <StoredSession>[
        _session(id: 'older', configId: 'main', day: 1),
        _session(id: 'newer', configId: 'main', day: 9),
        // Half-formed rows happen; they must not take the list down with them.
        const StoredSession(
          id: 'undated',
          userId: 'user-1',
          trackConfigId: 'main',
        ),
      ],
    );
    await _settle(container, 'summit-point');

    expect(
      container
          .read(sessionsForTrackProvider('summit-point'))
          .map((StoredSession s) => s.id),
      <String>['newer', 'older', 'undated'],
    );
  });

  test('a track nobody has driven reports nothing', () async {
    final ProviderContainer container = _container(
      tracks: <StoredTrack>[_twoLayoutTrack()],
      sessions: <StoredSession>[
        _session(id: 'elsewhere', configId: 'watkins-glen-full', day: 3),
      ],
    );
    await _settle(container, 'summit-point');

    expect(container.read(sessionsForTrackProvider('summit-point')), isEmpty);
  });

  test('an unknown track is empty rather than an error', () async {
    final ProviderContainer container = _container(
      tracks: const <StoredTrack>[],
      sessions: <StoredSession>[
        _session(id: 'anything', configId: 'main', day: 1),
      ],
    );

    expect(container.read(sessionsForTrackProvider('nope')), isEmpty);
  });
}
