import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/track_filters.dart';
import 'package:orion/features/tracks/application/track_listing.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/stored_track.dart';

StoredTrack _track({
  required String id,
  required String name,
  String? country,
  List<TrackType> types = const <TrackType>[TrackType.car],
  GeoPoint? center,
}) {
  return StoredTrack(
    id: id,
    name: name,
    official: true,
    types: types,
    configs: const <StoredTrackConfig>[],
    country: country,
    center: center,
  );
}

/// Roughly Washington DC — Summit Point is close, Barber is far.
const GeoPoint _origin = GeoPoint(latitude: 38.9072, longitude: -77.0369);

final StoredTrack _summit = _track(
  id: 'summit',
  name: 'Summit Point',
  country: 'United States',
  center: const GeoPoint(latitude: 39.2360, longitude: -77.9713),
);
final StoredTrack _barber = _track(
  id: 'barber',
  name: 'Barber Motorsports Park',
  country: 'United States',
  center: const GeoPoint(latitude: 33.5320, longitude: -86.6190),
);
final StoredTrack _kart = _track(
  id: 'kart',
  name: 'Allsports Grand Prix',
  country: 'United States',
  types: const <TrackType>[TrackType.kart],
  center: const GeoPoint(latitude: 39.0, longitude: -77.5),
);
final StoredTrack _placeless = _track(id: 'nowhere', name: 'Zed Circuit');

final List<StoredTrack> _all = <StoredTrack>[
  _summit,
  _barber,
  _kart,
  _placeless,
];

List<String> _names(List<TrackListing> listings) => <String>[
  for (final TrackListing l in listings) l.track.name,
];

void main() {
  group('sorting', () {
    test('distance puts the nearest circuit first', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(),
        origin: _origin,
      );

      expect(_names(result).first, 'Allsports Grand Prix');
      expect(_names(result)[1], 'Summit Point');
      expect(_names(result)[2], 'Barber Motorsports Park');
    });

    test('a track with no location sorts last, not at the equator', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(),
        origin: _origin,
      );

      expect(_names(result).last, 'Zed Circuit');
    });

    test('falls back to alphabetical when there is no position', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(),
      );

      expect(_names(result).first, 'Allsports Grand Prix');
      expect(_names(result).last, 'Zed Circuit');
      expect(result.every((TrackListing l) => l.distance == null), isTrue);
    });

    test('alphabetical ignores case', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: <StoredTrack>[
          _track(id: 'a', name: 'zandvoort'),
          _track(id: 'b', name: 'Assen'),
        ],
        filters: const TrackFilters(sort: TrackSort.alphabetical),
      );

      expect(_names(result), <String>['Assen', 'zandvoort']);
    });

    test('alphabetical descending reverses the order', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(sort: TrackSort.alphabeticalDescending),
      );

      expect(_names(result).first, 'Zed Circuit');
      expect(_names(result).last, 'Allsports Grand Prix');
    });

    test('measures distance when a position is available', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: <StoredTrack>[_summit],
        filters: const TrackFilters(),
        origin: _origin,
      );

      // About 50 miles west of DC.
      expect(result.single.distance!.miles, closeTo(51, 5));
    });
  });

  group('filtering', () {
    test('search matches the track name', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(query: 'summit'),
      );

      expect(_names(result), <String>['Summit Point']);
    });

    test('search matches the country', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(query: 'united'),
      );

      expect(result, hasLength(3));
    });

    test('search ignores case and surrounding space', () {
      expect(
        applyTrackFilters(
          tracks: _all,
          filters: const TrackFilters(query: '  BARBER '),
        ),
        hasLength(1),
      );
    });

    test('an empty type set means every type', () {
      expect(
        applyTrackFilters(tracks: _all, filters: const TrackFilters()),
        hasLength(4),
      );
    });

    test('a type filter keeps only that type', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(types: <TrackType>{TrackType.kart}),
      );

      expect(_names(result), <String>['Allsports Grand Prix']);
    });

    test('multi-select is a union, not an intersection', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(
          types: <TrackType>{TrackType.car, TrackType.kart},
        ),
      );

      expect(result, hasLength(4));
    });

    test('search and type filter combine', () {
      final List<TrackListing> result = applyTrackFilters(
        tracks: _all,
        filters: const TrackFilters(
          query: 'united',
          types: <TrackType>{TrackType.kart},
        ),
      );

      expect(_names(result), <String>['Allsports Grand Prix']);
    });
  });

  group('TrackFilters', () {
    test('is default only when nothing has been set', () {
      expect(const TrackFilters().isDefault, isTrue);
      expect(const TrackFilters(query: 'a').isDefault, isFalse);
      expect(
        const TrackFilters(types: <TrackType>{TrackType.rc}).isDefault,
        isFalse,
      );
      expect(
        const TrackFilters(sort: TrackSort.alphabetical).isDefault,
        isFalse,
      );
    });

    test('counts types and a non-default sort, but not the search box', () {
      // The search field is visible on its own, so badging it would be noise.
      expect(const TrackFilters(query: 'spa').activeCount, 0);
      expect(
        const TrackFilters(types: <TrackType>{TrackType.car}).activeCount,
        1,
      );
      expect(
        const TrackFilters(
          types: <TrackType>{TrackType.car, TrackType.kart},
          sort: TrackSort.alphabetical,
        ).activeCount,
        3,
      );
    });

    test('toggling a type adds then removes it', () {
      const TrackFilters filters = TrackFilters();

      final TrackFilters added = filters.toggleType(TrackType.rc);
      expect(added.types, <TrackType>{TrackType.rc});
      expect(added.toggleType(TrackType.rc).types, isEmpty);
    });

    test('clearing keeps the search text the user typed', () {
      const TrackFilters filters = TrackFilters(
        query: 'spa',
        types: <TrackType>{TrackType.car},
        sort: TrackSort.alphabetical,
      );

      final TrackFilters cleared = filters.cleared();

      expect(cleared.query, 'spa');
      expect(cleared.types, isEmpty);
      expect(cleared.sort, TrackSort.distance);
    });

    test('has value equality, including the type set', () {
      expect(
        const TrackFilters(types: <TrackType>{TrackType.car, TrackType.kart}),
        const TrackFilters(types: <TrackType>{TrackType.kart, TrackType.car}),
      );
      expect(
        const TrackFilters(query: 'a'),
        isNot(const TrackFilters(query: 'b')),
      );
    });
  });
}
