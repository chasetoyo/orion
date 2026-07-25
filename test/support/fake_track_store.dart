import 'dart:async';

import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/services/api/models/api_track.dart';
import 'package:raceline/services/database/stored_track.dart';
import 'package:raceline/services/database/track_store.dart';
import 'package:raceline/services/location/location_service.dart';

/// An in-memory [TrackStore].
///
/// Widget tests get their data from here rather than from drift: the point of
/// the interface is that the UI never knows which engine is behind it, and a
/// real database in a widget test would add native SQLite and async settling
/// for no coverage.
class FakeTrackStore implements TrackStore {
  FakeTrackStore([List<StoredTrack> initial = const <StoredTrack>[]])
    : _tracks = List<StoredTrack>.of(initial) {
    _controller.add(_tracks);
  }

  final List<StoredTrack> _tracks;
  final StreamController<List<StoredTrack>> _controller =
      StreamController<List<StoredTrack>>.broadcast();

  @override
  Stream<List<StoredTrack>> watchTracks() async* {
    yield _tracks;
    yield* _controller.stream;
  }

  @override
  Future<List<StoredTrack>> allTracks() async => _tracks;

  @override
  Future<StoredTrack?> trackById(String id) async {
    for (final StoredTrack track in _tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  @override
  Future<int> count() async => _tracks.length;

  @override
  Future<DateTime?> latestUpdatedAt() async => null;

  @override
  Future<void> clear() async {
    _tracks.clear();
    _controller.add(_tracks);
  }

  @override
  Future<void> upsertTracks(List<ApiTrackWithConfigs> tracks) async {}

  @override
  Future<void> replaceAll(List<ApiTrackWithConfigs> tracks) async {}
}

/// A [LocationService] that reports whatever the test wants.
class FakeLocationService implements LocationService {
  FakeLocationService({this.position, this.state = LocationAvailability.granted});

  final GeoPoint? position;
  final LocationAvailability state;

  @override
  Future<LocationAvailability> availability() async => state;

  @override
  Future<LocationAvailability> request() async => state;

  @override
  Future<GeoPoint?> current() async => state.isGranted ? position : null;
}

/// Builds a [StoredTrack] without going through the API models.
StoredTrack storedTrack({
  required String id,
  required String name,
  String? country = 'United States',
  List<TrackType> types = const <TrackType>[TrackType.car],
  GeoPoint? center,
  List<StoredTrackConfig> configs = const <StoredTrackConfig>[],
}) {
  return StoredTrack(
    id: id,
    name: name,
    official: true,
    types: types,
    configs: configs,
    country: country,
    center: center,
  );
}
