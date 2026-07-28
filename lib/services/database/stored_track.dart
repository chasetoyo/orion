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
    this.length,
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
  final Distance? length;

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
