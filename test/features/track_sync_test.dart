import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/tracks/application/track_sync_controller.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/api/tracks_api.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_track_store.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/database/track_store.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scripted_http_service.dart';
import '../support/track_fixtures.dart';

/// One page of `GET /api/v1/tracks`.
Map<String, Object?> _page(List<ApiTrackWithConfigs> tracks, {int? count}) {
  return <String, Object?>{
    'catalog_count': ?count,
    'tracks': <Map<String, Object?>>[
      for (final ApiTrackWithConfigs t in tracks) _encode(t),
    ],
    'limit': TracksApi.pageSize,
    'offset': 0,
  };
}

/// `GET /api/v1/tracks/ids`.
Map<String, Object?> _ids(List<ApiTrackWithConfigs> tracks) {
  return <String, Object?>{
    'ids': <String>[for (final ApiTrackWithConfigs t in tracks) t.track.id],
    'count': tracks.length,
  };
}

Map<String, Object?> _encode(ApiTrackWithConfigs entry) {
  return <String, Object?>{
    'track': <String, Object?>{
      'id': entry.track.id,
      'name': entry.track.name,
      'country': entry.track.country,
      'official': entry.track.official,
      'track_type': entry.track.trackType?.apiValue,
      'types': <String>[
        for (final TrackType t in entry.track.types) t.apiValue,
      ],
      'length_m': entry.track.lengthM,
      if (entry.track.center != null)
        'center': <String, double>{
          'lat': entry.track.center!.latitude,
          'lng': entry.track.center!.longitude,
        },
      if (entry.track.updatedAt != null)
        'updated_at': entry.track.updatedAt!.toIso8601String(),
    },
    'configs': <Map<String, Object?>>[
      for (final ApiTrackConfig c in entry.configs)
        <String, Object?>{
          'id': c.id,
          'track_id': c.trackId,
          'name': c.name,
          'is_default': c.isDefault,
          'official': c.official,
          'length_m': c.lengthM,
          'start_line': c.startLine,
          'split_lines': c.splitLines,
          'corners': c.corners,
          'sample_driving_line': c.sampleDrivingLine,
        },
    ],
  };
}

/// A page that is exactly full, so the sync loop asks for another.
List<ApiTrackWithConfigs> _fullPage() {
  return <ApiTrackWithConfigs>[
    for (int i = 0; i < TracksApi.pageSize; i++) distinctTrack(index: i),
  ];
}

void main() {
  late AppDatabase database;
  late TrackStore store;
  late InMemoryKeyValueStore prefs;

  ProviderContainer containerFor(ScriptedHttpService http) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        trackStoreProvider.overrideWithValue(store),
        keyValueStoreProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    database = AppDatabase.memory();
    store = DriftTrackStore(database);
    prefs = InMemoryKeyValueStore();
    addTearDown(database.close);
  });

  test('a cold start fetches everything and stores it', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[summitPoint(), barber()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    expect(await store.count(), 2);
    expect(http.paths, <String>['/api/v1/tracks']);
  });

  test('a cold start does not send updated_after', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[summitPoint()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    expect(http.queries.single.containsKey('updated_after'), isFalse);
  });

  test('a sync that sign-out overtook saves nothing', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[summitPoint()]),
    ])..gate = Completer<void>();
    final ProviderContainer container = containerFor(http);
    final Future<void> syncing = container
        .read(trackSyncControllerProvider.notifier)
        .sync();
    await pumpEventQueue();

    container.invalidate(trackSyncControllerProvider);
    http.gate!.complete();
    await syncing;

    expect(await store.count(), 0);
    expect(prefs.keys(), isEmpty);
  });

  test('a warm start syncs incrementally from the stored watermark', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[
      summitPoint(updatedAt: DateTime.utc(2026, 5, 20)),
    ]);
    prefs.setString(
      'tracks.noKartOnly.lastFullSyncAt',
      DateTime.utc(2026, 7, 20).toIso8601String(),
    );

    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[barber()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container
        .read(trackSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 7, 24));

    expect(
      http.queries.single['updated_after'],
      DateTime.utc(2026, 5, 20).toIso8601String(),
    );
    // Merged, not replaced.
    expect(await store.count(), 2);
  });

  test('a phone that has synced never rebuilds, however long ago', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[
      summitPoint(updatedAt: DateTime.utc(2026, 5, 20)),
    ]);
    prefs.setString(
      'tracks.noKartOnly.lastFullSyncAt',
      DateTime.utc(2025).toIso8601String(),
    );
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[]),
    ]);

    await containerFor(http)
        .read(trackSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 7, 24));

    expect(http.queries.single.containsKey('updated_after'), isTrue);
  });

  group('when the count differs', () {
    setUp(() async {
      await store.upsertTracks(<ApiTrackWithConfigs>[
        summitPoint(updatedAt: DateTime.utc(2026, 5, 20)),
        barber(),
      ]);
      await prefs.setString(
        'tracks.noKartOnly.lastFullSyncAt',
        DateTime.utc(2026, 7, 20).toIso8601String(),
      );
    });

    Future<ScriptedHttpService> syncWith(List<Object?> script) async {
      final ScriptedHttpService http = ScriptedHttpService(script);
      final ProviderContainer container = containerFor(http);
      await container.read(trackSyncControllerProvider.notifier).sync();
      expect(container.read(trackSyncControllerProvider).failure, isNull);
      expect(http.script, isEmpty);
      return http;
    }

    test('a removed track goes, by way of the ids alone', () async {
      final ScriptedHttpService http = await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[], count: 1),
        _ids(<ApiTrackWithConfigs>[barber()]),
      ]);

      expect(http.paths, <String>['/api/v1/tracks', '/api/v1/tracks/ids']);
      expect(http.queries.first.containsKey('updated_after'), isTrue);
      expect(http.queries.last['exclude_kart_only'], isTrue);
      expect(await store.trackIds(), <String>{barber().track.id});
    });

    test('the diff is counted before the comparison', () async {
      final ScriptedHttpService http = await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[distinctTrack(index: 1)], count: 3),
      ]);

      expect(http.paths, hasLength(1));
      expect(await store.count(), 3);
    });

    test('one removed and one missed in the same sync both settle', () async {
      final ApiTrackWithConfigs missed = distinctTrack(index: 1);
      final ApiTrackWithConfigs alsoMissed = distinctTrack(index: 2);
      final ScriptedHttpService http = await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[], count: 3),
        _ids(<ApiTrackWithConfigs>[barber(), missed, alsoMissed]),
        _encode(missed),
        _encode(alsoMissed),
      ]);

      expect(http.paths, hasLength(4));
      expect(await store.trackIds(), <String>{
        barber().track.id,
        missed.track.id,
        alsoMissed.track.id,
      });
    });

    test('a missing track that will not load is asked for once', () async {
      final ApiTrackWithConfigs missed = distinctTrack(index: 1);
      final ScriptedHttpService http = await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[], count: 3),
        _ids(<ApiTrackWithConfigs>[summitPoint(), barber(), missed]),
        const ServerFailure(statusCode: 500),
      ]);

      expect(http.paths, hasLength(3));
      expect(await store.count(), 2);
    });

    test('a failed id list deletes nothing', () async {
      await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[], count: 1),
        const NetworkFailure(),
      ]);

      expect(await store.count(), 2);
    });

    test('a server that sends no count is not asked for ids', () async {
      final ScriptedHttpService http = await syncWith(<Object?>[
        _page(<ApiTrackWithConfigs>[]),
      ]);

      expect(http.paths, hasLength(1));
      expect(await store.count(), 2);
    });

    test('a sign-out during the id request deletes nothing', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<ApiTrackWithConfigs>[], count: 1),
        _ids(<ApiTrackWithConfigs>[barber()]),
      ])..gate = Completer<void>();
      final ProviderContainer container = containerFor(http);
      final Future<void> syncing = container
          .read(trackSyncControllerProvider.notifier)
          .sync();
      await pumpEventQueue();
      final Completer<void> idsGate = Completer<void>();
      final Completer<void> pageGate = http.gate!;
      http.gate = idsGate;
      pageGate.complete();
      await pumpEventQueue();
      container.invalidate(trackSyncControllerProvider);
      idsGate.complete();
      await syncing;

      expect(http.script, isEmpty);
      expect(await store.count(), 2);
    });
  });

  test('every sync asks for the catalog without kart-only tracks', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      _page(<ApiTrackWithConfigs>[barber()]),
      _page(<ApiTrackWithConfigs>[]),
    ]);
    final ProviderContainer container = containerFor(http);
    final TrackSyncController controller = container.read(
      trackSyncControllerProvider.notifier,
    );

    await controller.sync(now: DateTime.utc(2026, 7, 24));
    await controller.sync(now: DateTime.utc(2026, 7, 25));

    expect(http.queries, hasLength(3));
    for (final Map<String, Object?> query in http.queries) {
      expect(query['exclude_kart_only'], isTrue);
    }
  });

  test('stores no kart-only track a server without the filter sends', () async {
    // The kart track fills the page, so the next one must still be asked for.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[..._fullPage().skip(1), kartTrack()]),
      _page(<ApiTrackWithConfigs>[barber()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    expect(http.queries, hasLength(2));
    expect(await store.count(), TracksApi.pageSize);
    expect(await store.trackById(kartTrack().track.id), isNull);
  });

  test('a phone that synced before the filter loses its kart tracks', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint(), kartTrack()]);
    await prefs.setString(
      'tracks.lastFullSyncAt',
      DateTime.utc(2026, 7, 23).toIso8601String(),
    );
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[summitPoint(), kartTrack()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container
        .read(trackSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 7, 24));

    expect(http.queries.single.containsKey('updated_after'), isFalse);
    expect(await store.trackById(kartTrack().track.id), isNull);
    expect(await store.trackById(summitPoint().track.id), isNotNull);
  });

  test('only a track that takes karts and nothing else is kart-only', () {
    ApiTrack track({
      TrackType? primary,
      List<TrackType> types = const <TrackType>[],
    }) => ApiTrack(
      id: 't',
      name: 'T',
      official: true,
      trackType: primary,
      types: types,
    );
    const TrackType car = TrackType.car;
    const TrackType kart = TrackType.kart;

    expect(track(types: <TrackType>[kart]).isKartOnly, isTrue);
    expect(track(primary: kart).isKartOnly, isTrue);
    expect(track(types: <TrackType>[car, kart]).isKartOnly, isFalse);
    expect(
      track(primary: kart, types: <TrackType>[kart, car]).isKartOnly,
      isFalse,
    );
    expect(track(types: <TrackType>[car]).isKartOnly, isFalse);
    expect(track().isKartOnly, isFalse);
  });

  test('pages until a short page comes back', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      _page(<ApiTrackWithConfigs>[barber()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    expect(http.queries, hasLength(2));
    expect(http.queries[0]['offset'], 0);
    expect(http.queries[1]['offset'], TracksApi.pageSize);
  });

  test('survives the same track appearing on two pages', () async {
    // Offset pagination over a name-ordered list can repeat a row when the
    // server-side window shifts between requests. That must not abort the sync.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[
        ...List<ApiTrackWithConfigs>.generate(
          TracksApi.pageSize - 1,
          (int i) => distinctTrack(index: i),
        ),
        summitPoint(),
      ]),
      _page(<ApiTrackWithConfigs>[summitPoint(), barber()]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    expect(container.read(trackSyncControllerProvider).failure, isNull);
    // The repeat is collapsed, not stored twice.
    expect(await store.count(), TracksApi.pageSize + 1);
  });

  test('a failure leaves stored data untouched and reports itself', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[summitPoint()]);
    prefs.setString(
      'tracks.noKartOnly.lastFullSyncAt',
      DateTime.utc(2026, 7, 20).toIso8601String(),
    );

    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const NetworkFailure(),
    ]);
    final ProviderContainer container = containerFor(http);

    await container
        .read(trackSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 7, 24));

    expect(
      container.read(trackSyncControllerProvider).failure,
      isA<NetworkFailure>(),
    );
    expect(await store.count(), 1, reason: 'the catalog survives a bad sync');
  });

  test('a failure midway through paging discards the partial result', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(_fullPage()),
      const ServerFailure(statusCode: 500),
    ]);
    final ProviderContainer container = containerFor(http);

    await container.read(trackSyncControllerProvider.notifier).sync();

    // Half a catalog written over nothing is worse than nothing.
    expect(await store.count(), 0);
    expect(
      container.read(trackSyncControllerProvider).failure,
      isA<ServerFailure>(),
    );
  });

  test('an empty incremental response writes nothing', () async {
    await store.upsertTracks(<ApiTrackWithConfigs>[
      summitPoint(updatedAt: DateTime.utc(2026, 5, 20)),
    ]);
    prefs.setString(
      'tracks.noKartOnly.lastFullSyncAt',
      DateTime.utc(2026, 7, 20).toIso8601String(),
    );

    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[]),
    ]);
    final ProviderContainer container = containerFor(http);

    await container
        .read(trackSyncControllerProvider.notifier)
        .sync(now: DateTime.utc(2026, 7, 24));

    expect(await store.count(), 1);
    expect(container.read(trackSyncControllerProvider).failure, isNull);
  });

  test('overlapping calls do not double-fetch', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<ApiTrackWithConfigs>[summitPoint()]),
    ]);
    final ProviderContainer container = containerFor(http);
    final TrackSyncController controller = container.read(
      trackSyncControllerProvider.notifier,
    );

    await Future.wait(<Future<void>>[controller.sync(), controller.sync()]);

    expect(http.paths, hasLength(1));
  });

  group('refreshManually', () {
    test('issues a real request on the first call', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _page(<ApiTrackWithConfigs>[summitPoint()]),
      ]);
      final ProviderContainer container = containerFor(http);

      await container
          .read(trackSyncControllerProvider.notifier)
          .refreshManually(now: DateTime.utc(2026, 7, 25));

      expect(http.paths, <String>['/api/v1/tracks']);
      expect(await store.count(), 1);
    });

    test(
      'a second call inside the cooldown issues no request, but still completes',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _page(<ApiTrackWithConfigs>[summitPoint()]),
        ]);
        final ProviderContainer container = containerFor(http);
        final TrackSyncController controller = container.read(
          trackSyncControllerProvider.notifier,
        );
        final DateTime first = DateTime.utc(2026, 7, 25);

        await controller.refreshManually(now: first);
        await controller.refreshManually(
          now: first.add(const Duration(seconds: 5)),
        );

        // The second pull faked it — no second HTTP call — but the call
        // above still returned rather than hanging.
        expect(http.paths, hasLength(1));
      },
    );

    test('a config created by this driver is theirs to edit', () async {
      // The server filters configs to `official OR created_by = caller`, so a
      // non-null created_by on a row that got here means it is ours.
      const StoredTrackConfig mine = StoredTrackConfig(
        id: 'config-1',
        trackId: 'track-1',
        name: 'Club layout',
        isDefault: false,
        official: false,
        createdBy: 'user-1',
      );
      const StoredTrackConfig seeded = StoredTrackConfig(
        id: 'config-2',
        trackId: 'track-1',
        name: 'Full course',
        isDefault: true,
        official: true,
      );

      expect(mine.isMine, isTrue);
      expect(seeded.isMine, isFalse);
    });
  });
}
