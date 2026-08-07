import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/lap_timer/application/nearest_track.dart';
import 'package:orion/services/database/stored_track.dart';

import '../support/fake_track_store.dart';

StoredTrack _track({
  required String id,
  required String name,
  GeoPoint? center,
}) {
  return storedTrack(
    id: id,
    name: name,
    center: center,
    configs: <StoredTrackConfig>[
      StoredTrackConfig(
        id: '$id-full',
        trackId: id,
        name: 'Full',
        isDefault: true,
        official: true,
        length: const Distance.fromMetres(3000),
        startLine: '[39.1,-77.9,39.11,-77.91]',
      ),
    ],
  );
}

// Roughly 11 km apart in latitude at these longitudes.
const GeoPoint _paddock = GeoPoint(latitude: 39.10, longitude: -77.90);
const GeoPoint _nearby = GeoPoint(latitude: 39.20, longitude: -77.90);
const GeoPoint _faraway = GeoPoint(latitude: 45.00, longitude: -77.90);
const GeoPoint _further = GeoPoint(latitude: 50.00, longitude: -77.90);

void main() {
  test('returns the closest track inside the radius', () {
    final NearbyTrack? found = findNearestTrack(
      tracks: <StoredTrack>[
        _track(id: 'far', name: 'Far', center: _faraway),
        _track(id: 'near', name: 'Near', center: _nearby),
      ],
      origin: _paddock,
    );

    expect(found?.track.id, 'near');
    expect(found!.distance.kilometres, lessThan(25));
  });

  test('returns nothing when every track is beyond the radius', () {
    expect(
      findNearestTrack(
        tracks: <StoredTrack>[_track(id: 'far', name: 'Far', center: _faraway)],
        origin: _paddock,
      ),
      isNull,
    );
  });

  test('returns nothing without a position — there is nothing to measure', () {
    expect(
      findNearestTrack(
        tracks: <StoredTrack>[
          _track(id: 'near', name: 'Near', center: _nearby),
        ],
        origin: null,
      ),
      isNull,
    );
  });

  test(
    'skips tracks with no centre rather than treating them as the equator',
    () {
      expect(
        findNearestTrack(
          tracks: <StoredTrack>[_track(id: 'nowhere', name: 'Nowhere')],
          origin: _paddock,
        ),
        isNull,
      );
    },
  );

  test('an empty catalogue is not an error', () {
    expect(
      findNearestTrack(tracks: const <StoredTrack>[], origin: _paddock),
      isNull,
    );
  });

  test('no radius takes the closest track however far away it is', () {
    final NearbyTrack? found = findNearestTrack(
      tracks: <StoredTrack>[
        _track(id: 'far', name: 'Far', center: _faraway),
        _track(id: 'further', name: 'Further', center: _further),
      ],
      origin: _paddock,
      radius: null,
    );

    expect(found?.track.id, 'far');
    expect(found!.distance.kilometres, greaterThan(25));
  });

  test('a narrower radius can rule the same track out', () {
    expect(
      findNearestTrack(
        tracks: <StoredTrack>[
          _track(id: 'near', name: 'Near', center: _nearby),
        ],
        origin: _paddock,
        radius: const Distance.fromKilometres(1),
      ),
      isNull,
    );
  });
}
