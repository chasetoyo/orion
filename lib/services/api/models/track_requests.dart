import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import 'api_track.dart';
import 'track_geometry.dart';

/// Request bodies for the track write routes, mirroring Perseus'
/// `CreateTrackInput`, `UpdateTrackInput`, `CreateTrackConfigInput` and
/// `UpdateTrackConfigInput` (`internal/model/model.go`).
///
/// Every optional field there is a Go pointer, and the update handlers
/// (`hasTrackUpdates` / `hasTrackConfigUpdates` in `track_service.go`) reject
/// a request whose fields are all nil with a 400. Unmarshaling a JSON `null`
/// into a Go pointer produces the same nil as an absent key, so **an unset
/// field must be omitted from the map, never sent as `null`** — sending null
/// would look identical to "not provided" on the fields that count toward
/// that check, while wasting the wire, and for a scalar field it also means
/// there is no way to represent "clear this" over the API at all: absent and
/// null are the same nil on the other side. That is a server-side limitation,
/// not something a smarter client encoding can work around, so it is simply
/// left unsupported here.

/// `model.TrackBounds` — request-only. Nothing on this client reads a track's
/// bounds back, so there is no corresponding field on [ApiTrack] to parse
/// this into; it exists purely so a create/update request can set one.
@immutable
class TrackBounds {
  const TrackBounds({
    required this.north,
    required this.east,
    required this.south,
    required this.west,
  });

  /// Degrees. The server rejects `north <= south`, `east <= west`, or a
  /// latitude/longitude outside ±90/±180 — not re-validated here.
  final double north;
  final double east;
  final double south;
  final double west;

  Map<String, Object?> toJson() => <String, Object?>{
    'north': north,
    'east': east,
    'south': south,
    'west': west,
  };
}

/// `model.CreateTrackInput`.
@immutable
class CreateTrackRequest {
  const CreateTrackRequest({
    required this.name,
    this.lengthM,
    this.altitudeM,
    this.country,
    this.official,
    this.trackType,
    this.bounds,
    this.center,
    this.types,
  });

  final String name;
  final int? lengthM;
  final int? altitudeM;
  final String? country;
  final bool? official;
  final TrackType? trackType;
  final TrackBounds? bounds;
  final GeoPoint? center;

  /// Null leaves the server to default; an empty (non-null) list is a
  /// deliberate "no types" rather than "don't ask".
  final List<TrackType>? types;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    if (lengthM != null) 'length_m': lengthM,
    if (altitudeM != null) 'altitude_m': altitudeM,
    if (country != null) 'country': country,
    if (official != null) 'official': official,
    if (trackType != null) 'track_type': trackType!.apiValue,
    if (bounds != null) 'bounds': bounds!.toJson(),
    if (center != null) 'center': _centerJson(center!),
    if (types != null)
      'types': <String>[for (final TrackType t in types!) t.apiValue],
  };
}

/// `model.UpdateTrackInput` — every field optional, per the file doc comment.
@immutable
class UpdateTrackRequest {
  const UpdateTrackRequest({
    this.name,
    this.lengthM,
    this.altitudeM,
    this.country,
    this.official,
    this.trackType,
    this.bounds,
    this.center,
    this.types,
  });

  final String? name;
  final int? lengthM;
  final int? altitudeM;
  final String? country;
  final bool? official;
  final TrackType? trackType;
  final TrackBounds? bounds;
  final GeoPoint? center;
  final List<TrackType>? types;

  Map<String, Object?> toJson() => <String, Object?>{
    if (name != null) 'name': name,
    if (lengthM != null) 'length_m': lengthM,
    if (altitudeM != null) 'altitude_m': altitudeM,
    if (country != null) 'country': country,
    if (official != null) 'official': official,
    if (trackType != null) 'track_type': trackType!.apiValue,
    if (bounds != null) 'bounds': bounds!.toJson(),
    if (center != null) 'center': _centerJson(center!),
    if (types != null)
      'types': <String>[for (final TrackType t in types!) t.apiValue],
  };
}

/// `model.CreateTrackConfigInput` — only [name] is required, the rest is
/// geometry and layout flags.
@immutable
class CreateTrackConfigRequest {
  const CreateTrackConfigRequest({
    required this.name,
    this.isDefault,
    this.official,
    this.bridgeToGate,
    this.hillClimb,
    this.hillClimbWithoutStart,
    this.lengthM,
    this.startLine,
    this.splitLines,
    this.finishLine,
    this.corners,
    this.sampleDrivingLine,
  });

  final String name;
  final bool? isDefault;
  final bool? official;
  final bool? bridgeToGate;
  final bool? hillClimb;
  final bool? hillClimbWithoutStart;
  final double? lengthM;
  final GeoSegment? startLine;
  final List<GeoSegment>? splitLines;
  final GeoSegment? finishLine;
  final List<GeoPoint>? corners;
  final TrackPath? sampleDrivingLine;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    if (isDefault != null) 'is_default': isDefault,
    if (official != null) 'official': official,
    if (bridgeToGate != null) 'bridge_to_gate': bridgeToGate,
    if (hillClimb != null) 'hill_climb': hillClimb,
    if (hillClimbWithoutStart != null)
      'hill_climb_without_start': hillClimbWithoutStart,
    if (lengthM != null) 'length_m': lengthM,
    if (startLine != null)
      'start_line': TrackGeometry.encodeSegment(startLine!),
    if (splitLines != null)
      'split_lines': TrackGeometry.encodeSegments(splitLines!),
    if (finishLine != null)
      'finish_line': TrackGeometry.encodeSegment(finishLine!),
    if (corners != null) 'corners': TrackGeometry.encodePoints(corners!),
    if (sampleDrivingLine != null)
      'sample_driving_line': TrackGeometry.encodePath(sampleDrivingLine!),
  };
}

/// `model.UpdateTrackConfigInput` — every field optional, per the file doc
/// comment. Also the one place `deleted` is settable: soft-deleting a
/// configuration goes through this update, not through
/// `DELETE .../configs/{id}`, which Perseus reserves for the row itself.
@immutable
class UpdateTrackConfigRequest {
  const UpdateTrackConfigRequest({
    this.name,
    this.isDefault,
    this.official,
    this.deleted,
    this.bridgeToGate,
    this.hillClimb,
    this.hillClimbWithoutStart,
    this.lengthM,
    this.startLine,
    this.splitLines,
    this.finishLine,
    this.corners,
    this.sampleDrivingLine,
  });

  final String? name;
  final bool? isDefault;
  final bool? official;
  final bool? deleted;
  final bool? bridgeToGate;
  final bool? hillClimb;
  final bool? hillClimbWithoutStart;
  final double? lengthM;
  final GeoSegment? startLine;
  final List<GeoSegment>? splitLines;
  final GeoSegment? finishLine;
  final List<GeoPoint>? corners;
  final TrackPath? sampleDrivingLine;

  Map<String, Object?> toJson() => <String, Object?>{
    if (name != null) 'name': name,
    if (isDefault != null) 'is_default': isDefault,
    if (official != null) 'official': official,
    if (deleted != null) 'deleted': deleted,
    if (bridgeToGate != null) 'bridge_to_gate': bridgeToGate,
    if (hillClimb != null) 'hill_climb': hillClimb,
    if (hillClimbWithoutStart != null)
      'hill_climb_without_start': hillClimbWithoutStart,
    if (lengthM != null) 'length_m': lengthM,
    if (startLine != null)
      'start_line': TrackGeometry.encodeSegment(startLine!),
    if (splitLines != null)
      'split_lines': TrackGeometry.encodeSegments(splitLines!),
    if (finishLine != null)
      'finish_line': TrackGeometry.encodeSegment(finishLine!),
    if (corners != null) 'corners': TrackGeometry.encodePoints(corners!),
    if (sampleDrivingLine != null)
      'sample_driving_line': TrackGeometry.encodePath(sampleDrivingLine!),
  };
}

Map<String, double> _centerJson(GeoPoint point) => <String, double>{
  'lat': point.latitude,
  'lng': point.longitude,
};
