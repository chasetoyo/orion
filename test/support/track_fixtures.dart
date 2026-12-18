import 'package:orion/services/api/models/api_track.dart';

/// Track fixtures built from real rows in Perseus' seed migration
/// (`internal/db/migrations/20260402000002_seed_tracks.sql`).
///
/// The geometry below is copied verbatim, trimmed to a handful of points. That
/// matters: these shapes are `json.RawMessage` passthroughs on the server, so
/// nothing but our own parser validates them. Using real payloads means a shape
/// change upstream breaks a test rather than a screen.
const String summitPointId = '0b342c1e-9a18-4e35-9064-6d41911d101a';
const String barberId = '07191a78-a1c4-4c3e-9f2c-c71a24e99b87';

/// A private, user-created track — not from the seed migration, since none
/// exist there yet. `official: false` and a non-null `user_id` are exactly
/// the shape the server sends for a track owned by the caller.
const String ownedTrackId = '5b6d0a2b-7e3d-4b7a-9c2e-1a9f2d6c4e11';
const String ownedTrackUserId = 'a3f1c9d2-6b4e-4c1a-8f7d-2e9b5c3a1d70';

/// `[lat1, lng1, lat2, lng2]` — a two-point segment across the track.
const List<double> startLineJson = <double>[
  39.23519136790488,
  -77.96889568240593,
  39.23525888732046,
  -77.96917999656151,
];

/// `[[lat1, lng1, lat2, lng2], ...]`
const List<List<double>> splitLinesJson = <List<double>>[
  <double>[
    39.23602182228302,
    -77.97176241874695,
    39.23583908300282,
    -77.9720877717734,
  ],
  <double>[
    39.24047136602343,
    -77.97378835572438,
    39.24057004079778,
    -77.97398683919148,
  ],
];

/// `[[lat, lng], ...]` — corner apexes.
const List<List<double>> cornersJson = <List<double>>[
  <double>[39.23088481303808, -77.97128257011587],
  <double>[39.23132527324153, -77.9717546389025],
  <double>[39.23476575402727, -77.97110017990286],
  <double>[39.23797978702678, -77.9735420947394],
  <double>[39.2390600469445, -77.97430384209963],
];

/// `{"points": [{lat, lng, prev, next}], "closed": bool, "inDir": int}` —
/// the racing line, with cubic Bézier control handles.
const Map<String, Object?> sampleDrivingLineJson = <String, Object?>{
  'points': <Map<String, Object?>>[
    <String, Object?>{
      'lat': 39.231102490151244,
      'lng': -77.97079991650212,
      'prev': <String, double>{
        'lat': 39.23134765154328,
        'lng': -77.9706899459325,
      },
      'next': <String, double>{
        'lat': 39.2308573279027,
        'lng': -77.97090988707173,
      },
    },
    <String, Object?>{
      'lat': 39.23053944676282,
      'lng': -77.97153215956318,
      'prev': <String, double>{
        'lat': 39.23042517541296,
        'lng': -77.97105204414952,
      },
      'next': <String, double>{
        'lat': 39.2306537179266,
        'lng': -77.97201227497685,
      },
    },
    <String, Object?>{
      'lat': 39.23121052748039,
      'lng': -77.97210615229237,
      'prev': <String, double>{
        'lat': 39.231021462045206,
        'lng': -77.97208201241124,
      },
      'next': <String, double>{
        'lat': 39.231399592406206,
        'lng': -77.9721302921735,
      },
    },
    <String, Object?>{
      'lat': 39.2319563960417,
      'lng': -77.9720072165751,
      'prev': <String, double>{
        'lat': 39.231663173732315,
        'lng': -77.97209860971101,
      },
      'next': <String, double>{
        'lat': 39.2322031440613,
        'lng': -77.97193030850454,
      },
    },
  ],
  'closed': true,
  'inDir': 0,
};

Map<String, Object?> _configJson({
  required String id,
  required String trackId,
  required String name,
  required bool isDefault,
  double? lengthM,
  String? direction,
  bool withDrivingLine = true,
}) {
  return <String, Object?>{
    'id': id,
    'track_id': trackId,
    'name': name,
    'is_default': isDefault,
    'official': true,
    'length_m': ?lengthM,
    'direction': ?direction,
    'start_line': startLineJson,
    'split_lines': splitLinesJson,
    'corners': cornersJson,
    // Roughly half the seeded configurations have no driving line, so the
    // fixture can produce that case too.
    if (withDrivingLine) 'sample_driving_line': sampleDrivingLineJson,
  };
}

/// A two-layout road course with full geometry.
ApiTrackWithConfigs summitPoint({
  List<String> configNames = const <String>['Club', 'Short'],
  List<TrackType> types = const <TrackType>[TrackType.car],
  DateTime? updatedAt,
  bool withDrivingLine = true,
}) {
  return ApiTrackWithConfigs.fromJson(<String, Object?>{
    'track': <String, Object?>{
      'id': summitPointId,
      'name': 'Summit Point',
      'country': 'United States',
      'official': true,
      'track_type': 'car',
      'types': <String>[for (final TrackType t in types) t.apiValue],
      'length_m': 3219,
      'center': <String, double>{'lat': 39.2360, 'lng': -77.9713},
      if (updatedAt != null) 'updated_at': updatedAt.toIso8601String(),
    },
    'configs': <Map<String, Object?>>[
      for (int i = 0; i < configNames.length; i++)
        _configJson(
          id: '$summitPointId-config-$i',
          trackId: summitPointId,
          name: configNames[i],
          isDefault: i == 0,
          lengthM: i == 0 ? 3219 : 2735,
          // Only the first layout has enough corners for the server to say.
          direction: i == 0 ? 'cw' : null,
          withDrivingLine: withDrivingLine,
        ),
    ],
  });
}

/// A second track, further south, for distance-ordering assertions.
ApiTrackWithConfigs barber({DateTime? updatedAt, bool withDrivingLine = true}) {
  return ApiTrackWithConfigs.fromJson(<String, Object?>{
    'track': <String, Object?>{
      'id': barberId,
      'name': 'Barber Motorsports Park',
      'country': 'United States',
      'official': true,
      'track_type': 'car',
      'types': <String>['car'],
      'length_m': 3830,
      'center': <String, double>{'lat': 33.5320, 'lng': -86.6190},
      if (updatedAt != null) 'updated_at': updatedAt.toIso8601String(),
    },
    'configs': <Map<String, Object?>>[
      _configJson(
        id: '$barberId-config-0',
        trackId: barberId,
        name: 'Default',
        isDefault: true,
        lengthM: 3830,
        withDrivingLine: withDrivingLine,
      ),
    ],
  });
}

/// A uniquely-identified track, for filling pages in pagination tests.
ApiTrackWithConfigs distinctTrack({required int index}) {
  final String id = 'generated-track-$index';
  return ApiTrackWithConfigs.fromJson(<String, Object?>{
    'track': <String, Object?>{
      'id': id,
      'name': 'Circuit $index',
      'country': 'United States',
      'official': true,
      'track_type': 'car',
      'types': <String>['car'],
      'length_m': 3000 + index,
    },
    'configs': <Map<String, Object?>>[
      _configJson(
        id: '$id-config-0',
        trackId: id,
        name: 'Default',
        isDefault: true,
        lengthM: 3000 + index.toDouble(),
      ),
    ],
  });
}

/// A private track owned by the signed-in driver — no `official` flag and a
/// `user_id`, exactly what the scoped list endpoint sends back for the
/// caller's own creations.
ApiTrackWithConfigs ownedTrack({DateTime? updatedAt}) {
  return ApiTrackWithConfigs.fromJson(<String, Object?>{
    'track': <String, Object?>{
      'id': ownedTrackId,
      'name': 'My Home Track',
      'country': 'United States',
      'official': false,
      'track_type': 'car',
      'types': <String>['car'],
      'length_m': 2100,
      'center': <String, double>{'lat': 40.7128, 'lng': -74.0060},
      'user_id': ownedTrackUserId,
      if (updatedAt != null) 'updated_at': updatedAt.toIso8601String(),
    },
    'configs': <Map<String, Object?>>[
      _configJson(
        id: '$ownedTrackId-config-0',
        trackId: ownedTrackId,
        name: 'Default',
        isDefault: true,
        lengthM: 2100,
      ),
    ],
  });
}

/// A kart track: short, different type, and no driving line at all — the
/// fallback case the layout painter has to survive.
ApiTrackWithConfigs kartTrack({DateTime? updatedAt}) {
  const String id = '4e3d7320-b5c5-4dcc-ac8b-17c4f842a0a9';
  return ApiTrackWithConfigs.fromJson(<String, Object?>{
    'track': <String, Object?>{
      'id': id,
      'name': 'TCKC tri-city',
      'country': 'United States',
      'official': true,
      'track_type': 'kart',
      'types': <String>['kart'],
      'length_m': 148,
      'center': <String, double>{
        'lat': 46.35018453058477,
        'lng': -119.3456775120644,
      },
      if (updatedAt != null) 'updated_at': updatedAt.toIso8601String(),
    },
    'configs': <Map<String, Object?>>[
      <String, Object?>{
        'id': '$id-config-0',
        'track_id': id,
        'name': 'Default',
        'is_default': true,
        'official': true,
        'length_m': 148.0,
        'corners': cornersJson,
        // No sample_driving_line, exactly as seeded.
      },
    ],
  });
}
