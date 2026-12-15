import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/tracks/application/track_removal_controller.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

StoredTrack _track() => storedTrack(
  id: 'track-1',
  name: 'Airfield Sprint',
  userId: 'user-1',
  configs: <StoredTrackConfig>[
    const StoredTrackConfig(
      id: 'config-1',
      trackId: 'track-1',
      name: 'Main',
      isDefault: true,
      official: false,
      createdBy: 'user-1',
    ),
    const StoredTrackConfig(
      id: 'config-2',
      trackId: 'track-1',
      name: 'Short',
      isDefault: false,
      official: false,
      createdBy: 'user-1',
    ),
  ],
);

ProviderContainer _container(ScriptedHttpService http, FakeTrackStore store) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(http),
      trackStoreProvider.overrideWithValue(store),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a deleted track leaves the local catalog immediately', () async {
    // The list endpoint hard-filters deleted rows, so a sync can never tell
    // us it went — the removal has to be applied here.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
    final FakeTrackStore store = FakeTrackStore(<StoredTrack>[_track()]);
    final ProviderContainer container = _container(http, store);

    final bool ok = await container
        .read(trackRemovalControllerProvider.notifier)
        .removeTrack('track-1');

    expect(ok, isTrue);
    expect(http.paths.single, '/api/v1/tracks/track-1');
    expect(await store.allTracks(), isEmpty);
  });

  test('a refused delete leaves the local row alone', () async {
    // Removing it locally on a failure would hide a track that still exists,
    // and the next full rebuild would bring it back with no explanation.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
    ]);
    final FakeTrackStore store = FakeTrackStore(<StoredTrack>[_track()]);
    final ProviderContainer container = _container(http, store);

    final bool ok = await container
        .read(trackRemovalControllerProvider.notifier)
        .removeTrack('track-1');

    expect(ok, isFalse);
    expect(container.read(trackRemovalControllerProvider), isA<AppFailure>());
    expect(await store.allTracks(), hasLength(1));
  });

  test('deleting one layout leaves the track and its others', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
    final FakeTrackStore store = FakeTrackStore(<StoredTrack>[_track()]);
    final ProviderContainer container = _container(http, store);

    final bool ok = await container
        .read(trackRemovalControllerProvider.notifier)
        .removeConfig('track-1', 'config-1');

    expect(ok, isTrue);
    expect(http.paths.single, '/api/v1/tracks/track-1/configs/config-1');
    final List<StoredTrack> tracks = await store.allTracks();
    expect(tracks.single.configs.map((StoredTrackConfig c) => c.id), <String>[
      'config-2',
    ]);
  });

  test('deleting the selected layout clears the timer selection', () async {
    // selectedTrackProvider already degrades to null when the picked layout is
    // not in the catalogue, so this is not a crash fix — it is keeping the
    // persisted key honest, so it does not outlive the layout in preferences.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
    final FakeTrackStore store = FakeTrackStore(<StoredTrack>[_track()]);
    final ProviderContainer container = _container(http, store);
    await container
        .read(selectedTrackConfigIdProvider.notifier)
        .select('config-1');

    await container
        .read(trackRemovalControllerProvider.notifier)
        .removeConfig('track-1', 'config-1');

    expect(container.read(selectedTrackConfigIdProvider), isNull);
  });

  test('deleting a track clears a selection that lived on it', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
    final FakeTrackStore store = FakeTrackStore(<StoredTrack>[_track()]);
    final ProviderContainer container = _container(http, store);
    await container
        .read(selectedTrackConfigIdProvider.notifier)
        .select('config-2');

    await container
        .read(trackRemovalControllerProvider.notifier)
        .removeTrack('track-1');

    expect(container.read(selectedTrackConfigIdProvider), isNull);
  });
}
