import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import 'json.dart';

/// `model.TrackType` — the kind of vehicle a circuit is built for.
enum TrackType {
  car('car'),
  kart('kart'),
  rc('rc');

  const TrackType(this.apiValue);

  final String apiValue;

  /// Unrecognised values map to null rather than throwing, so a track type
  /// added server-side doesn't break an older build.
  static TrackType? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final TrackType type in TrackType.values) {
      if (type.apiValue == normalized) return type;
    }
    return null;
  }

  static List<TrackType> listFromApi(Object? value) {
    if (value is! List<Object?>) return const <TrackType>[];
    return <TrackType>[
      for (final Object? entry in value)
        if (fromApi(entry is String ? entry : null) case final TrackType type)
          type,
    ];
  }
}

/// Which way a layout is driven, as Perseus derives it from corner order.
enum TrackDirection {
  clockwise('cw'),
  anticlockwise('ccw');

  const TrackDirection(this.apiValue);

  final String apiValue;

  /// Null for absent or unrecognised: Perseus omits it for a layout with
  /// fewer than three corners, and unknown is not the same as either way.
  static TrackDirection? fromApi(String? value) {
    for (final TrackDirection direction in TrackDirection.values) {
      if (direction.apiValue == value) return direction;
    }
    return null;
  }
}

/// `model.Track`.
///
/// Note there is no city: the backend stores `country` only, so the secondary
/// line on a track row reads country and type.
@immutable
class ApiTrack {
  const ApiTrack({
    required this.id,
    required this.name,
    required this.official,
    this.lengthM,
    this.altitudeM,
    this.country,
    this.trackType,
    this.types = const <TrackType>[],
    this.center,
    this.updatedAt,
    this.userId,
  });

  factory ApiTrack.fromJson(Map<String, Object?> json) {
    return ApiTrack(
      id: json.string('id'),
      name: json.string('name'),
      official: json.boolean('official'),
      lengthM: json.integerOrNull('length_m'),
      altitudeM: json.integerOrNull('altitude_m'),
      country: json.stringOrNull('country'),
      trackType: TrackType.fromApi(json.stringOrNull('track_type')),
      types: TrackType.listFromApi(json['types']),
      center: _centerFromJson(json.objectOrNull('center')),
      updatedAt: json.dateTimeOrNull('updated_at'),
      userId: json.stringOrNull('user_id'),
    );
  }

  static GeoPoint? _centerFromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final double? lat = json.doubleOrNull('lat');
    final double? lng = json.doubleOrNull('lng');
    if (lat == null || lng == null) return null;
    return GeoPoint(latitude: lat, longitude: lng);
  }

  final String id;
  final String name;
  final bool official;

  /// Circuit length. Whole metres on the track record; configurations carry a
  /// more precise value of their own.
  final int? lengthM;

  final int? altitudeM;
  final String? country;

  /// The primary type. [types] is the full set, and a track can be both — a
  /// venue that runs cars and karts on the same tarmac.
  final TrackType? trackType;
  final List<TrackType> types;

  /// Used for the distance-from-driver sort. Null for tracks that were created
  /// without a location, which sort last.
  final GeoPoint? center;

  final DateTime? updatedAt;

  /// Owning user, for a private track. Null for every official track and,
  /// today, for every track in the catalog — this is the first field that
  /// reads it, ahead of user-created tracks actually existing.
  final String? userId;

  Distance? get length =>
      lengthM == null ? null : Distance.fromMetres(lengthM!.toDouble());

  /// Every type this venue supports, falling back to the single field when the
  /// array is empty.
  List<TrackType> get allTypes {
    if (types.isNotEmpty) return types;
    final TrackType? primary = trackType;
    return primary == null ? const <TrackType>[] : <TrackType>[primary];
  }

  /// Takes karts and nothing else. A venue that also takes cars is not, and
  /// neither is a track that names no type at all.
  bool get isKartOnly {
    final List<TrackType> all = allTypes;
    return all.isNotEmpty && all.every((TrackType t) => t == TrackType.kart);
  }
}

/// `model.TrackConfig` — one layout of a track.
///
/// The geometry fields stay as raw JSON here and are parsed on demand by
/// `TrackGeometry`, so syncing hundreds of configurations doesn't pay to
/// decode Bézier paths nobody has looked at yet.
@immutable
class ApiTrackConfig {
  const ApiTrackConfig({
    required this.id,
    required this.trackId,
    required this.name,
    required this.isDefault,
    required this.official,
    this.createdBy,
    this.hasSessions = false,
    this.lengthM,
    this.direction,
    this.startLine,
    this.finishLine,
    this.splitLines,
    this.corners,
    this.sampleDrivingLine,
  });

  factory ApiTrackConfig.fromJson(Map<String, Object?> json) {
    return ApiTrackConfig(
      id: json.string('id'),
      trackId: json.string('track_id'),
      name: json.string('name'),
      isDefault: json.boolean('is_default'),
      official: json.boolean('official'),
      createdBy: json.stringOrNull('created_by'),
      hasSessions: json.boolean('has_sessions'),
      lengthM: json.doubleOrNull('length_m'),
      direction: TrackDirection.fromApi(json.stringOrNull('direction')),
      startLine: json['start_line'],
      finishLine: json['finish_line'],
      splitLines: json['split_lines'],
      corners: json['corners'],
      sampleDrivingLine: json['sample_driving_line'],
    );
  }

  final String id;
  final String trackId;
  final String name;
  final bool isDefault;
  final bool official;

  /// Who made this layout. Null for every seeded one.
  final String? createdBy;

  /// Whether a session has been timed on this layout, by anyone. A layout with
  /// sessions is locked against editing server-side. Absent on a server that
  /// predates the lock, which reads as false — the server re-checks on edit.
  final bool hasSessions;

  final double? lengthM;

  /// Read-only: the server derives it from [corners].
  final TrackDirection? direction;

  // Opaque until drawn. See TrackGeometry.
  final Object? startLine;
  final Object? finishLine;
  final Object? splitLines;
  final Object? corners;
  final Object? sampleDrivingLine;

  Distance? get length =>
      lengthM == null ? null : Distance.fromMetres(lengthM!);
}

/// `model.TrackWithConfigs` — what the list endpoint returns per track.
@immutable
class ApiTrackWithConfigs {
  const ApiTrackWithConfigs({required this.track, required this.configs});

  factory ApiTrackWithConfigs.fromJson(Map<String, Object?> json) {
    final Object? rawConfigs = json['configs'];
    return ApiTrackWithConfigs(
      track: ApiTrack.fromJson(json.objectOrNull('track') ?? json),
      configs: <ApiTrackConfig>[
        if (rawConfigs is List<Object?>)
          for (final Object? entry in rawConfigs)
            if (entry is Map<Object?, Object?>)
              ApiTrackConfig.fromJson(<String, Object?>{
                for (final MapEntry<Object?, Object?> e in entry.entries)
                  '${e.key}': e.value,
              }),
      ],
    );
  }

  final ApiTrack track;
  final List<ApiTrackConfig> configs;

  /// The layout to draw on the track row. Falls back to the first
  /// configuration when none is flagged default.
  ApiTrackConfig? get defaultConfig {
    if (configs.isEmpty) return null;
    for (final ApiTrackConfig config in configs) {
      if (config.isDefault) return config;
    }
    return configs.first;
  }
}

/// `model.TrackListResponse` — one page of the catalog.
@immutable
class ApiTrackPage {
  const ApiTrackPage({required this.tracks, this.catalogCount});

  factory ApiTrackPage.fromJson(Map<String, Object?> json) {
    final Object? raw = json['tracks'];
    return ApiTrackPage(
      tracks: <ApiTrackWithConfigs>[
        if (raw is List<Object?>)
          for (final Object? entry in raw)
            if (entry is Map<Object?, Object?>)
              ApiTrackWithConfigs.fromJson(<String, Object?>{
                for (final MapEntry<Object?, Object?> e in entry.entries)
                  '${e.key}': e.value,
              }),
      ],
      catalogCount: json.integerOrNull('catalog_count'),
    );
  }

  final List<ApiTrackWithConfigs> tracks;

  /// How many tracks the whole catalog holds, not just this page or this diff.
  /// Null from a Perseus that does not count them yet.
  final int? catalogCount;
}
