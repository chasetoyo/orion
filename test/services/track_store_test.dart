import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_track_store.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/database/track_store.dart';

import '../support/track_fixtures.dart';

void main() {
  late AppDatabase database;
  late TrackStore store;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftTrackStore(database);
    addTearDown(database.close);
  });

  group('upsertTracks', () {
    test('stores a track and its configurations', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      final List<StoredTrack> tracks = await store.allTracks();
      expect(tracks, hasLength(1));
      expect(tracks.single.name, 'Summit Point');
      expect(tracks.single.country, 'United States');
      expect(tracks.single.configs, hasLength(2));
      expect(tracks.single.defaultConfig?.name, 'Club');
    });

    test('is idempotent', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      expect(await store.count(), 1);
      expect((await store.allTracks()).single.configs, hasLength(2));
    });

    test('drops configurations that are no longer sent', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      // The upstream track lost its "Short" layout.
      await store.upsertTracks(<ApiTrackWithConfigs>[
        summitPoint(configNames: <String>['Club']),
      ]);

      final StoredTrack track = (await store.allTracks()).single;
      expect(track.configs, hasLength(1));
      expect(track.configs.single.name, 'Club');
    });

    test('keeps geometry as text, unparsed', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      final StoredTrackConfig config =
          (await store.allTracks()).single.defaultConfig!;
      expect(config.sampleDrivingLine, contains('"points"'));
      expect(config.startLine, isNotNull);
    });

    test('direction and length round-trip; absent stays null', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      final List<StoredTrackConfig> configs =
          (await store.allTracks()).single.configs;
      expect(configs[0].direction, TrackDirection.clockwise);
      expect(configs[0].length?.metres, 3219);
      expect(configs[1].direction, isNull);
    });

    test('preserves multiple types', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[
        summitPoint(types: <TrackType>[TrackType.car, TrackType.kart]),
      ]);

      expect((await store.allTracks()).single.types, <TrackType>[
        TrackType.car,
        TrackType.kart,
      ]);
    });

    test('userId survives a round trip and marks the track as mine', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[
        summitPoint(),
        ownedTrack(),
      ]);

      final List<StoredTrack> tracks = await store.allTracks();
      final StoredTrack official = tracks.firstWhere(
        (StoredTrack t) => t.id == summitPointId,
      );
      final StoredTrack owned = tracks.firstWhere(
        (StoredTrack t) => t.id == ownedTrackId,
      );

      expect(official.userId, isNull);
      expect(official.isMine, isFalse);
      expect(owned.userId, ownedTrackUserId);
      expect(owned.isMine, isTrue);
    });
  });

  group('replaceAll', () {
    test('swaps the catalog wholesale', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint(), barber()]);
      expect(await store.count(), 2);

      await store.replaceAll(<ApiTrackWithConfigs>[barber()]);

      final List<StoredTrack> tracks = await store.allTracks();
      expect(tracks, hasLength(1));
      expect(tracks.single.name, 'Barber Motorsports Park');
    });

    test('removes orphaned configurations', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      await store.replaceAll(<ApiTrackWithConfigs>[barber()]);

      final StoredTrack track = (await store.allTracks()).single;
      expect(
        track.configs.every((StoredTrackConfig c) => c.trackId == track.id),
        isTrue,
      );
    });

    test('carries userId through a full rebuild', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      await store.replaceAll(<ApiTrackWithConfigs>[barber(), ownedTrack()]);

      final StoredTrack owned = (await store.allTracks()).firstWhere(
        (StoredTrack t) => t.id == ownedTrackId,
      );
      expect(owned.userId, ownedTrackUserId);
      expect(owned.isMine, isTrue);
    });
  });

  test('deleteTracks takes the named tracks and their layouts', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[
      summitPoint(),
      barber(),
      ownedTrack(),
    ]);

    await store.deleteTracks(<String>{summitPoint().track.id, ownedTrackId});

    expect(await store.trackIds(), <String>{barber().track.id});
    final Set<String> layoutTracks = <String>{
      for (final TrackConfigRow row
          in await database.select(database.trackConfigRows).get())
        row.trackId,
    };
    expect(layoutTracks, <String>{barber().track.id});
  });

  group('queries', () {
    test('count distinguishes a cold start from a warm one', () async {
      expect(await store.count(), 0);
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);
      expect(await store.count(), 1);
    });

    test('latestUpdatedAt is the sync watermark', () async {
      expect(await store.latestUpdatedAt(), isNull);

      await store.upsertTracks(<ApiTrackWithConfigs>[
        summitPoint(updatedAt: DateTime.utc(2026, 3)),
        barber(updatedAt: DateTime.utc(2026, 5, 20)),
      ]);

      expect(await store.latestUpdatedAt(), DateTime.utc(2026, 5, 20));
    });

    test(
      'trackById returns the track with only its own configurations',
      () async {
        await store.upsertTracks(<ApiTrackWithConfigs>[
          summitPoint(),
          barber(),
        ]);

        final StoredTrack? track = await store.trackById(summitPointId);

        expect(track, isNotNull);
        expect(track!.name, 'Summit Point');
        expect(track.configs, hasLength(2));
      },
    );

    test('trackById returns null for an unknown id', () async {
      expect(await store.trackById('nope'), isNull);
    });

    test('watchTracks re-emits when the catalog changes', () async {
      // Waiting on a specific value rather than on "the second emission":
      // drift may coalesce the initial read with the write that lands right
      // behind it, in which case there is no second emission to skip to.
      final Future<List<StoredTrack>> populated = store
          .watchTracks()
          .firstWhere((List<StoredTrack> tracks) => tracks.isNotEmpty)
          .timeout(const Duration(seconds: 5));

      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      expect(await populated, hasLength(1));
    });

    test('watchTracks starts from whatever is already stored', () async {
      await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);

      expect(await store.watchTracks().first, hasLength(1));
    });

    test('clearPrivate keeps the official catalog', () async {
      Map<String, Object?> config(
        String id,
        String track, {
        bool mine = false,
      }) {
        return <String, Object?>{
          'id': id,
          'track_id': track,
          'name': id,
          if (mine) 'created_by': 'user-1' else 'official': true,
        };
      }

      await store.upsertTracks(<ApiTrackWithConfigs>[
        ApiTrackWithConfigs.fromJson(<String, Object?>{
          'track': <String, Object?>{
            'id': 'shared',
            'name': 'Shared',
            'official': true,
          },
          'configs': <Object?>[
            config('shared-club', 'shared'),
            config('shared-mine', 'shared', mine: true),
          ],
        }),
        ApiTrackWithConfigs.fromJson(<String, Object?>{
          'track': <String, Object?>{
            'id': 'own',
            'name': 'Own',
            'user_id': 'user-1',
          },
          'configs': <Object?>[config('own-lot', 'own', mine: true)],
        }),
      ]);

      await store.clearPrivate();

      final StoredTrack left = (await store.allTracks()).single;
      expect(left.id, 'shared');
      expect(left.configs.single.id, 'shared-club');
      expect(
        await database.select(database.trackConfigRows).get(),
        hasLength(1),
      );
    });
  });
}
