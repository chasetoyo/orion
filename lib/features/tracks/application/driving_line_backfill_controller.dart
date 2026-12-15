import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/api/models/track_requests.dart';
import '../../../services/api/tracks_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/database/track_store.dart';
import 'driving_line_backfill.dart';
import 'track_sync_controller.dart';

/// Gives a driver-authored track its shape, from the first lap driven on it.
///
/// The editor authors timing lines and nothing else, so a track created in the
/// paddock has no outline: the row icon is a neutral ring and the map shows
/// the lines alone. This closes that loop. It runs once a session has been
/// accepted by the server, takes that session's first completed lap, and
/// PATCHes the configuration's `sample_driving_line` with it. The renderer
/// needs no changes at all — it already prefers a driving line over everything
/// else — so the track simply acquires its shape.
///
/// **Failure is silent and retryable.** A missed backfill costs a drawing, not
/// a session: the next lap driven on the same configuration will try again,
/// because the only thing that stops it is the column being filled in. Nothing
/// here is allowed to affect whether an upload is considered to have
/// succeeded.
class DrivingLineBackfillController extends Notifier<void> {
  @override
  void build() {}

  /// Backfills the configuration [recording] was driven on, if it needs it.
  ///
  /// Returns whether the server accepted a new driving line — which is the
  /// caller's cue that the local catalog is now behind.
  Future<bool> backfillFor({
    required RecordedSession recording,
    required List<RecordedSample> samples,
  }) async {
    final String? configId = recording.trackConfigId;
    // A free drive has no configuration, so there is nothing to draw on.
    if (configId == null) return false;

    final StoredTrackConfig? config = await _configById(configId);
    if (config == null) return false;

    // Already drawn. First lap wins: a later, faster lap would be a slightly
    // better line, but re-drawing a track under a driver who has learned to
    // recognise its shape is a worse trade than the tidier curve is worth.
    if (config.sampleDrivingLine != null) return false;

    // Layouts this driver did not create are refused by the server, and an
    // attempt that always fails is worse than not making it. The seeded
    // catalog gets its geometry from `cmd/derive-geometry` server-side.
    if (!config.isMine) return false;

    final List<GeoPoint> lap = _firstCompletedLap(samples);
    final TrackPath? path = DrivingLineBackfill.pathFrom(
      lap,
      closed: _isClosed(config),
    );
    if (path == null) return false;

    final Result<ApiTrackConfig> updated = await ref
        .read(tracksApiProvider)
        .updateTrackConfig(
          config.trackId,
          config.id,
          UpdateTrackConfigRequest(sampleDrivingLine: path),
        );

    switch (updated) {
      case Ok<ApiTrackConfig>():
        // Pull it straight back down: the list and the map read from the local
        // catalog, so without this the track keeps its ring until some later
        // sync happens to run.
        await ref.read(trackSyncControllerProvider.notifier).sync();
        return true;
      case Err<ApiTrackConfig>(:final Object failure):
        debugPrint('Orion: driving line backfill failed: $failure');
        return false;
    }
  }

  /// The samples of the earliest lap that was actually completed.
  ///
  /// Lap 0 is the out-lap — a drive from the pits to the start line, which is
  /// not a shape. Anything above it is a lap between two crossings, so the
  /// lowest such number is a full circuit of the track and nothing else.
  static List<GeoPoint> _firstCompletedLap(List<RecordedSample> samples) {
    int? lap;
    for (final RecordedSample sample in samples) {
      if (sample.lapNumber < 1) continue;
      if (lap == null || sample.lapNumber < lap) lap = sample.lapNumber;
    }
    if (lap == null) return const <GeoPoint>[];

    return <GeoPoint>[
      for (final RecordedSample sample in samples)
        if (sample.lapNumber == lap)
          GeoPoint(latitude: sample.lat, longitude: sample.lng),
    ];
  }

  /// Whether the lap ends where it began.
  ///
  /// A configuration with no finish line of its own finishes on its start
  /// line, which is what a circuit is. A separate finish line means a hill
  /// climb or a point-to-point stage, and joining its last fix back to its
  /// first would draw a road nobody drove.
  static bool _isClosed(StoredTrackConfig config) {
    final GeoSegment? finish = TrackGeometry.parseSegment(config.finishLine);
    if (finish == null) return true;
    return finish == TrackGeometry.parseSegment(config.startLine);
  }

  /// Configurations are only reachable through their track, and the catalog is
  /// small enough that a scan once per uploaded session costs nothing — far
  /// less than widening [TrackStore] with a lookup nothing else wants.
  Future<StoredTrackConfig?> _configById(String configId) async {
    final List<StoredTrack> tracks = await ref
        .read(trackStoreProvider)
        .allTracks();
    for (final StoredTrack track in tracks) {
      for (final StoredTrackConfig config in track.configs) {
        if (config.id == configId) return config;
      }
    }
    return null;
  }
}

final NotifierProvider<DrivingLineBackfillController, void>
drivingLineBackfillControllerProvider =
    NotifierProvider<DrivingLineBackfillController, void>(
      DrivingLineBackfillController.new,
      name: 'drivingLineBackfill',
    );
