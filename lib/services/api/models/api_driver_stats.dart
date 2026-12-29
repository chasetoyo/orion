import 'package:flutter/foundation.dart';

import 'json.dart';

/// `model.DriverStats` — a driver's all-time totals.
///
/// The response also carries counts and scores. They are not read: the app
/// works those out from the sessions it holds, so the figure on the profile
/// and the sessions behind it can't disagree.
@immutable
class ApiDriverStats {
  const ApiDriverStats({
    required this.distanceM,
    required this.drivingTimeMs,
    required this.lapCount,
    this.tracks,
    this.updating = false,
  });

  factory ApiDriverStats.fromJson(Map<String, Object?> json) {
    return ApiDriverStats(
      distanceM: json.doubleValue('distance_m'),
      drivingTimeMs: json.integer('driving_time_ms'),
      lapCount: json.integer('lap_count'),
      tracks: json['tracks'] is List<Object?>
          ? json.objectList<ApiTrackTotals>('tracks', ApiTrackTotals.fromJson)
          : null,
      updating: json.boolean('updating'),
    );
  }

  final double distanceM;

  /// Time spent moving, so a stop in the pits is not counted.
  final int drivingTimeMs;

  final int lapCount;

  /// The same totals split by track. Null from a server that predates the
  /// split, which is not the same as a driver with no sessions.
  final List<ApiTrackTotals>? tracks;

  /// The server is still processing a session, so these are about to change.
  final bool updating;

  Map<String, Object?> toJson() => <String, Object?>{
    'distance_m': distanceM,
    'driving_time_ms': drivingTimeMs,
    'lap_count': lapCount,
    'tracks': tracks
        ?.map((ApiTrackTotals track) => track.toJson())
        .toList(growable: false),
    'updating': updating,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiDriverStats &&
          other.distanceM == distanceM &&
          other.drivingTimeMs == drivingTimeMs &&
          other.lapCount == lapCount &&
          listEquals(other.tracks, tracks) &&
          other.updating == updating;

  @override
  int get hashCode => Object.hash(
    distanceM,
    drivingTimeMs,
    lapCount,
    tracks == null ? null : Object.hashAll(tracks!),
    updating,
  );
}

/// `model.DriverTrackTotals` — one track's share of the totals.
@immutable
class ApiTrackTotals {
  const ApiTrackTotals({
    required this.distanceM,
    required this.drivingTimeMs,
    required this.lapCount,
    this.trackId,
  });

  factory ApiTrackTotals.fromJson(Map<String, Object?> json) {
    return ApiTrackTotals(
      trackId: json.stringOrNull('track_id'),
      distanceM: json.doubleValue('distance_m'),
      drivingTimeMs: json.integer('driving_time_ms'),
      lapCount: json.integer('lap_count'),
    );
  }

  /// Null for sessions with no track, such as free drives.
  final String? trackId;

  final double distanceM;
  final int drivingTimeMs;
  final int lapCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'track_id': trackId,
    'distance_m': distanceM,
    'driving_time_ms': drivingTimeMs,
    'lap_count': lapCount,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiTrackTotals &&
          other.trackId == trackId &&
          other.distanceM == distanceM &&
          other.drivingTimeMs == drivingTimeMs &&
          other.lapCount == lapCount;

  @override
  int get hashCode => Object.hash(trackId, distanceM, drivingTimeMs, lapCount);
}
