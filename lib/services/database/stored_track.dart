import 'package:flutter/foundation.dart';

import '../../core/units/geo_point.dart';
import '../../core/units/measurements.dart';
import '../api/models/api_track.dart';

/// A track as the app holds it — read from the local database, not the wire.
///
/// Deliberately free of both `drift` and the API models, so features depend on
/// neither. Geometry stays as raw JSON text and is parsed by `TrackGeometry`
/// only when a layout is drawn.
@immutable
class StoredTrack {
  const StoredTrack({
    required this.id,
    required this.name,
    required this.official,
    required this.types,
    required this.configs,
    this.country,
    this.trackType,
    this.length,
    this.center,
    this.updatedAt,
    this.userId,
  });

  final String id;
  final String name;
  final bool official;
  final List<TrackType> types;
  final List<StoredTrackConfig> configs;

  final String? country;
  final TrackType? trackType;
  final Distance? length;

  /// Null for tracks stored without a location; those sort last under the
  /// distance ordering rather than pretending to be at the equator.
  final GeoPoint? center;

  final DateTime? updatedAt;

  /// Owning user, for a private track. Null for every official track.
  final String? userId;

  /// Whether this track belongs to the signed-in driver.
  ///
  /// Deliberately *not* a comparison against the current user's id. That id
  /// only comes from `backendUserProvider`, which is `autoDispose` and
  /// network-backed — unreachable at a paddock with no signal, which is
  /// exactly where this app gets used. Instead this leans on the server's
  /// list-query invariant: `GET /api/v1/tracks` scopes its results to
  /// `official = true OR user_id = caller`, so the server never hands this
  /// device a track owned by anyone else. A non-null [userId] on a row that
  /// made it into the local catalog is therefore always the signed-in user's,
  /// with no lookup required. Do not "fix" this into an id comparison.
  bool get isMine => userId != null;

  /// The layout drawn on the list row.
  StoredTrackConfig? get defaultConfig {
    if (configs.isEmpty) return null;
    for (final StoredTrackConfig config in configs) {
      if (config.isDefault) return config;
    }
    return configs.first;
  }

  /// Every type this venue supports, falling back to the single field.
  List<TrackType> get allTypes {
    if (types.isNotEmpty) return types;
    final TrackType? primary = trackType;
    return primary == null ? const <TrackType>[] : <TrackType>[primary];
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredTrack && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One layout of a track.
@immutable
class StoredTrackConfig {
  const StoredTrackConfig({
    required this.id,
    required this.trackId,
    required this.name,
    required this.isDefault,
    required this.official,
    this.createdBy,
    this.hasSessions = false,
    this.length,
    this.direction,
    this.startLine,
    this.finishLine,
    this.splitLines,
    this.corners,
    this.sampleDrivingLine,
  });

  final String id;
  final String trackId;
  final String name;
  final bool isDefault;
  final bool official;

  /// Who made this layout. Null for every seeded one. The server only ever
  /// sends this device configs it may see (its list filters to
  /// `official = true OR created_by = caller`), so a non-null value here means
  /// the layout is this driver's — which is what gates editing and deleting it.
  final String? createdBy;

  final Distance? length;

  /// Null when the server could not tell, which is not the same as either way.
  final TrackDirection? direction;

  /// See [createdBy]. Mirrors [StoredTrack.isMine].
  bool get isMine => createdBy != null;

  /// Whether any session has been timed on this layout, as the server last
  /// reported it.
  final bool hasSessions;

  /// Whether this layout can be edited: only one a driver made, and only until
  /// a session is timed on it. Its timing lines are what those laps were
  /// measured against, so moving them would quietly change what every lap
  /// time on it means. The server enforces the same rule and answers 409; this
  /// is so the app can show the lock instead of offering an edit it refuses.
  bool get isEditable => isMine && !hasSessions;

  // Raw JSON, parsed on demand.
  final String? startLine;
  final String? finishLine;
  final String? splitLines;
  final String? corners;
  final String? sampleDrivingLine;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredTrackConfig && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
