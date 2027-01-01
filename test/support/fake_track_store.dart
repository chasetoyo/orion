import 'dart:async';

import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/database/track_store.dart';
import 'package:orion/services/location/location_service.dart';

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

  /// What a sync does when the server has a new copy of [track].
  void put(StoredTrack track) {
    _tracks
      ..removeWhere((StoredTrack t) => t.id == track.id)
      ..add(track);
    // A new list, or a provider holding the last one sees no change.
    _controller.add(List<StoredTrack>.of(_tracks));
  }

  @override
  Future<Set<String>> trackIds() async => <String>{
    for (final StoredTrack track in _tracks) track.id,
  };

  @override
  Future<DateTime?> latestUpdatedAt() async => null;

  @override
  Future<void> clearPrivate() async {
    _tracks.removeWhere((StoredTrack track) => !track.official);
    _controller.add(_tracks);
  }

  @override
  Future<void> deleteTrack(String id) => deleteTracks(<String>{id});

  @override
  Future<void> deleteTracks(Set<String> ids) async {
    _tracks.removeWhere((StoredTrack track) => ids.contains(track.id));
    _controller.add(_tracks);
  }

  @override
  Future<void> deleteConfig(String configId) async {
    for (int i = 0; i < _tracks.length; i++) {
      final StoredTrack track = _tracks[i];
      if (!track.configs.any((StoredTrackConfig c) => c.id == configId)) {
        continue;
      }
      _tracks[i] = StoredTrack(
        id: track.id,
        name: track.name,
        official: track.official,
        types: track.types,
        configs: <StoredTrackConfig>[
          for (final StoredTrackConfig config in track.configs)
            if (config.id != configId) config,
        ],
        country: track.country,
        trackType: track.trackType,
        length: track.length,
        center: track.center,
        updatedAt: track.updatedAt,
        userId: track.userId,
      );
    }
    _controller.add(_tracks);
  }

  @override
  Future<void> upsertTracks(List<ApiTrackWithConfigs> tracks) async {}

  @override
  Future<void> replaceAll(List<ApiTrackWithConfigs> tracks) async {}
}

/// A [LocationService] that reports whatever the test wants.
///
/// [fixes] drives [watch]: hand it a controller's stream to feed a synthetic
/// drive through the recorder one fix at a time, or leave it null for the
/// screens that only ever ask for a single position.
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.position,
    this.state = LocationAvailability.grantedAlways,
    Stream<PositionFix>? fixes,
  }) : _fixes = fixes;

  GeoPoint? position;
  LocationAvailability state;
  final Stream<PositionFix>? _fixes;

  /// What [state] becomes once [request] has been answered, standing in for a
  /// driver tapping Allow. Null leaves the answer unchanged, which is what a
  /// refusal looks like.
  LocationAvailability? grantOnRequest;

  /// Where [position] lands once permission is granted, since a fake that
  /// already held a fix could never show the list re-sorting.
  GeoPoint? positionOnGrant;

  /// Set by [request], so a test can assert a prompt was actually raised.
  int requestCount = 0;

  /// Set by [openAppSettings] / [openLocationSettings].
  bool didOpenAppSettings = false;
  bool didOpenLocationSettings = false;

  @override
  Future<LocationAvailability> availability() async => state;

  @override
  Future<LocationAvailability> request() async {
    requestCount++;
    final LocationAvailability? granted = grantOnRequest;
    if (granted != null) {
      state = granted;
      if (positionOnGrant != null) position = positionOnGrant;
    }
    return state;
  }

  @override
  Future<GeoPoint?> current() async => state.isGranted ? position : null;

  /// What the phone remembers, before [position] has been found.
  GeoPoint? remembered;

  @override
  Future<GeoPoint?> lastKnown() async => state.isGranted ? remembered : null;

  @override
  Stream<PositionFix> watch() => _fixes ?? const Stream<PositionFix>.empty();

  @override
  Future<void> openAppSettings() async {
    didOpenAppSettings = true;
  }

  @override
  Future<void> openLocationSettings() async {
    didOpenLocationSettings = true;
  }
}

/// Builds a [StoredTrack] without going through the API models.
StoredTrack storedTrack({
  required String id,
  required String name,
  String? country = 'United States',
  List<TrackType> types = const <TrackType>[TrackType.car],
  GeoPoint? center,
  List<StoredTrackConfig> configs = const <StoredTrackConfig>[],
  String? userId,
}) {
  return StoredTrack(
    id: id,
    name: name,
    official: userId == null,
    types: types,
    configs: configs,
    country: country,
    center: center,
    userId: userId,
  );
}
