import 'package:orion/services/api/models/api_session.dart';

/// Session/lap/telemetry fixtures shaped from Perseus' actual models
/// (`internal/model/model.go:338-477`), not guessed — there is no seed
/// migration for telemetry the way there is for tracks, since sessions are
/// created at runtime by the MQTT worker, so these are built by hand instead
/// of lifted from a fixture file.
const String sessionId = 'b4b6b6a0-2f2e-4f0c-9b0e-1a2b3c4d5e6f';
const String trackConfigId = 'summit-point-club';

/// A closed session with a resolvable track config.
///
/// [summaryStatus] defaults to what the session's own status implies, the way
/// Perseus backfilled the column: a live session has nothing to summarise and
/// is `pending`, a closed one that carries a [summary] projection is `ready`.
/// Pass it explicitly to build the states that do not follow from either — a
/// closed session mid-analysis, or one whose analysis has failed.
Map<String, Object?> sessionJson({
  String id = sessionId,
  String? trackConfigId = trackConfigId,
  String status = 'closed',
  String? summaryStatus,
  int? summaryAttempts,
  Map<String, Object?>? summary,
  DateTime? startedAt,
  DateTime? endedAt,
  DateTime? updatedAt,
}) {
  final DateTime start = startedAt ?? DateTime.utc(2026, 7, 20, 14);
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'track_config_id': ?trackConfigId,
    'status': status,
    'summary_status': summaryStatus ?? (summary == null ? 'pending' : 'ready'),
    'summary_attempts': summaryAttempts ?? 0,
    'summary': ?summary,
    'started_at': start.toIso8601String(),
    if (endedAt != null || status == 'closed' || status == 'historical')
      'ended_at': (endedAt ?? start.add(const Duration(minutes: 22)))
          .toIso8601String(),
    'created_at': start.toIso8601String(),
    'updated_at': (updatedAt ?? start).toIso8601String(),
    'deleted': false,
  };
}

/// The card projection embedded on a listed session — `model.SessionSummaryBrief`.
///
/// Six fields, the overall's reason and the stamp: no more. A fixture that
/// carried sub-scores or the full reasons map would let a parser reading the full summary's shape pass a test the real
/// list response would fail.
Map<String, Object?> summaryBriefJson({
  int? bestLapMs = 88_412,
  int? lapCount = 8,
  int? totalTimeMs = 721_840,
  double? topSpeedMph = 118.4,
  double? scoreOverall = 7.6,
  double? scoreConfidence = 0.71,
  String? scoreOverallReason,
  DateTime? computedAt,
}) {
  return <String, Object?>{
    'computed_at': ?computedAt?.toIso8601String(),
    'best_lap_ms': ?bestLapMs,
    'lap_count': ?lapCount,
    'total_time_ms': ?totalTimeMs,
    'top_speed_mph': ?topSpeedMph,
    // Go omits a nil pointer, so a withheld overall arrives as an absent key
    // rather than an explicit null — which is the case a card has to read as
    // "analysed, no verdict".
    'score_overall': ?scoreOverall,
    'score_confidence': ?scoreConfidence,
    'score_overall_reason': ?scoreOverallReason,
  };
}

/// A fully-scored v2 summary — every field present and every score real.
///
/// Deliberately carries **no** `score_performance` and no `score_handling`:
/// the first is gone from the response and the second is deprecated, and a
/// fixture that still sent them would let a parser reading the old names pass
/// a test the real server would fail.
Map<String, Object?> summaryJson({
  String id = sessionId,
  Map<String, String>? scoreReasons,
  Object? overrides,
}) {
  return <String, Object?>{
    'id': 'summary-$id',
    'session_id': id,
    'best_lap_ms': 88412,
    'avg_lap_ms': 90105,
    'lap_count': 8,
    'total_time_ms': 721_840,
    'top_speed_mph': 118.4,
    'top_accel_g': 1.32,
    'total_distance_m': 24310.5,
    'duration_ms': 1_502_300,
    'avg_speed_mph': 68.2,
    'max_lat_g': 1.12,
    'max_long_g': 0.87,
    'peak_g': 1.18,
    'sector_times_ms': null, // never populated server-side; must be ignored
    'score_version': 3,
    'score_pace': 6.4,
    'score_consistency': 7.9,
    'score_control': 7.1,
    'score_execution': 8.2,
    'control_grip_score': 6.2,
    'control_smooth_score': 8.45,
    'score_improvement': 5.9,
    'score_overall': 7.6,
    'score_confidence': 0.71,
    'score_reasons': ?scoreReasons,
    'pace_reference_ms': 86_300,
    'pace_reference_source': 'personal_best_vehicle',
    'theoretical_best_ms': 86_940,
    'clean_lap_count': 6,
    'segment_count': 8,
    'segment_source': 'split_lines',
    'corner_count': 11,
    'computed_at': DateTime.utc(2026, 7, 20, 14, 30).toIso8601String(),
    ...?(overrides as Map<String, Object?>?),
  };
}

/// A summary whose overall was withheld by the confidence floor.
///
/// **Not an error state.** The sub-scores survive and are still reported; only
/// the headline is missing, and the reason says why.
Map<String, Object?> lowConfidenceSummaryJson({String id = sessionId}) {
  final Map<String, Object?> json = summaryJson(
    id: id,
    scoreReasons: <String, String>{'score_overall': 'low_confidence'},
  )..remove('score_overall');
  json['score_confidence'] = 0.18;
  return json;
}

/// A free drive: measured, never scored, so every score is null with
/// `not_scored_free_drive`.
Map<String, Object?> freeDriveSummaryJson({String id = sessionId}) {
  return <String, Object?>{
    'id': 'summary-$id',
    'session_id': id,
    'top_speed_mph': 74.2,
    'top_accel_g': 1.04,
    'total_distance_m': 41_820.0,
    'duration_ms': 1_746_500,
    'avg_speed_mph': 53.6,
    'score_version': 4,
    'score_reasons': <String, String>{
      'score_overall': 'not_scored_free_drive',
      'score_pace': 'not_scored_free_drive',
      'score_consistency': 'not_scored_free_drive',
      'score_execution': 'not_scored_free_drive',
      'score_improvement': 'not_scored_free_drive',
      'score_control': 'not_scored_free_drive',
    },
    'computed_at': DateTime.utc(2026, 7, 20, 14, 30).toIso8601String(),
  };
}

/// The ranked time-loss list, sorted by `loss_ms` descending.
Map<String, Object?> opportunitiesJson({String id = sessionId}) {
  return <String, Object?>{
    'session_id': id,
    'clean_lap_count': 9,
    'theoretical_best_ms': 86_940,
    'best_lap_ms': 88_412,
    'segment_source': 'split_lines',
    'opportunities': <Map<String, Object?>>[
      <String, Object?>{
        'segment_index': 4,
        'best_ms': 8210,
        'best_lap_id': 'lap-7',
        'best_lap_number': 7,
        'median_ms': 8630,
        'loss_ms': 420,
        'lap_count': 9,
      },
      <String, Object?>{
        'segment_index': 1,
        'best_ms': 11_040,
        'best_lap_id': 'lap-3',
        'best_lap_number': 3,
        'median_ms': 11_250,
        'loss_ms': 210,
        'lap_count': 9,
      },
    ],
  };
}

/// What a layout with no split lines and no corners answers: a `200` with
/// nothing in it, and no source. Not an error.
Map<String, Object?> emptyOpportunitiesJson({String id = sessionId}) {
  return <String, Object?>{
    'session_id': id,
    'clean_lap_count': 0,
    'opportunities': <Map<String, Object?>>[],
  };
}

/// The lap × corner matrix and its ranking, ordered by `deficit_mph`.
Map<String, Object?> sessionCornersJson({String id = sessionId}) {
  return <String, Object?>{
    'session_id': id,
    'corner_count': 2,
    'corners': <Map<String, Object?>>[
      <String, Object?>{
        'id': 'corner-3-2',
        'lap_id': 'lap-3',
        'session_id': id,
        'lap_number': 3,
        'corner_index': 2,
        'apex_distance_m': 1284.5,
        'min_speed_mph': 42.1,
        'entry_speed_mph': 96.0,
        'exit_speed_mph': 71.3,
        'brake_point_m': 118.2,
        'max_brake_g': 0.94,
        'max_lat_g': 1.11,
        'exit_accel_time_ms': 1420,
      },
      <String, Object?>{
        'id': 'corner-7-2',
        'lap_id': 'lap-7',
        'session_id': id,
        'lap_number': 7,
        'corner_index': 2,
        'apex_distance_m': 1301.0,
        'min_speed_mph': 46.0,
        'entry_speed_mph': 97.2,
        'exit_speed_mph': 74.9,
        'brake_point_m': 104.0,
        'max_brake_g': 0.99,
        'max_lat_g': 1.16,
        'exit_accel_time_ms': 1290,
      },
    ],
    'summaries': <Map<String, Object?>>[
      <String, Object?>{
        'corner_index': 2,
        'best_min_speed_mph': 46.0,
        'best_lap_id': 'lap-7',
        'best_lap_number': 7,
        'median_min_speed_mph': 42.0,
        'deficit_mph': 4.0,
        'median_brake_point_m': 120.0,
        'best_brake_point_m': 104.0,
        'lap_count': 9,
      },
    ],
  };
}

/// The lap x segment matrix, two laps over three segments.
Map<String, Object?> segmentsJson({String id = sessionId}) {
  Map<String, Object?> segment({
    required int lapNumber,
    required int index,
    required int durationMs,
    required int entryOffsetMs,
  }) {
    return <String, Object?>{
      'id': 'seg-$lapNumber-$index',
      'lap_id': 'lap-$lapNumber',
      'session_id': id,
      'lap_number': lapNumber,
      'segment_index': index,
      'entry_offset_ms': entryOffsetMs,
      'duration_ms': durationMs,
      'entry_speed_mph': 96.2,
      'min_speed_mph': 41.8,
      'exit_speed_mph': 88.0,
      'max_lat_g': 1.04,
      'max_brake_g': 0.91,
    };
  }

  return <String, Object?>{
    'session_id': id,
    'segment_count': 3,
    'segment_source': 'split_lines',
    'segments': <Map<String, Object?>>[
      segment(lapNumber: 3, index: 0, durationMs: 30_000, entryOffsetMs: 0),
      segment(
        lapNumber: 3,
        index: 1,
        durationMs: 29_000,
        entryOffsetMs: 30_000,
      ),
      segment(
        lapNumber: 3,
        index: 2,
        durationMs: 29_940,
        entryOffsetMs: 59_000,
      ),
      segment(lapNumber: 7, index: 0, durationMs: 29_412, entryOffsetMs: 0),
      segment(
        lapNumber: 7,
        index: 1,
        durationMs: 29_500,
        entryOffsetMs: 29_412,
      ),
      segment(
        lapNumber: 7,
        index: 2,
        durationMs: 29_500,
        entryOffsetMs: 58_912,
      ),
    ],
  };
}

/// A delta trace over a short shared grid. Negative delta is faster.
Map<String, Object?> deltaJson({String id = sessionId}) {
  return <String, Object?>{
    'session_id': id,
    'lap_id': 'lap-7',
    'lap_number': 7,
    'duration_ms': 88_412,
    'distance_m': <double>[0, 40.5, 81.0, 121.5],
    'delta_ms': <double>[0, -12, -31, 44],
    'speed_mph': <double>[60.0, 74.5, 88.1, 91.0],
    'reference_speed_mph': <double>[59.0, 73.0, 86.0, 93.4],
    'path': <List<double>>[
      <double>[39.1, -77.9],
      <double>[39.101, -77.9],
      <double>[39.102, -77.9],
      <double>[39.103, -77.9],
    ],
    'reference_path': <List<double>>[
      <double>[39.1, -77.9001],
      <double>[39.101, -77.9001],
      <double>[39.102, -77.9001],
      <double>[39.103, -77.9001],
    ],
    'reference': <String, Object?>{
      'lap_id': 'lap-3',
      'lap_number': 3,
      'session_id': id,
      'duration_ms': 88_940,
      'source': 'session_best',
    },
  };
}

/// A g-g response whose axes were successfully rotated into the car's.
Map<String, Object?> ggJson({String id = sessionId, bool aligned = true}) {
  return <String, Object?>{
    'session_id': id,
    'aligned': aligned,
    if (aligned) ...<String, Object?>{
      'rotation_rad': 0.214,
      'rotation_confidence': 0.78,
    },
    'peak_g': 1.18,
    'roundness': 0.62,
    'sectors': <Map<String, Object?>>[
      <String, Object?>{
        'angle_rad': 0.0,
        'envelope_g': 0.94,
        'sample_count': 812,
      },
      <String, Object?>{
        'angle_rad': 1.57,
        'envelope_g': 1.02,
        'sample_count': 640,
      },
      <String, Object?>{
        'angle_rad': 3.14,
        'envelope_g': 1.11,
        'sample_count': 704,
      },
      <String, Object?>{
        'angle_rad': 4.71,
        'envelope_g': 0.98,
        'sample_count': 612,
      },
    ],
    'points': <Map<String, Object?>>[
      <String, Object?>{'long_g': -0.41, 'lat_g': 0.88},
      <String, Object?>{'long_g': 0.22, 'lat_g': -0.61},
    ],
  };
}

/// A speed-coloured trace over two positioned points.
Map<String, Object?> traceJson({String id = sessionId}) {
  return <String, Object?>{
    'session_id': id,
    'channel': 'speed',
    'min': 38.1,
    'max': 118.4,
    'points': <Map<String, Object?>>[
      <String, Object?>{
        'lat': 39.1,
        'lng': -77.9,
        'distance_m': 0.0,
        'elapsed_s': 0.0,
        'lap_number': 1,
        'value': 38.1,
      },
      <String, Object?>{
        'lat': 39.101,
        'lng': -77.9,
        'distance_m': 111.0,
        'elapsed_s': 4.2,
        'lap_number': 1,
        'value': 118.4,
      },
    ],
  };
}

/// A free drive's trace: no distance or lap on any point, as Perseus sends a
/// lap-less session, and a GPS dropout between the third and fourth points.
Map<String, Object?> driveTraceJson({
  String id = sessionId,
  String channel = 'speed',
  List<double> values = const <double>[0, 40, 74, 30],
}) {
  const List<double> elapsed = <double>[0, 60, 120, 600];
  return <String, Object?>{
    'session_id': id,
    'channel': channel,
    'min': values.reduce((double a, double b) => a < b ? a : b),
    'max': values.reduce((double a, double b) => a > b ? a : b),
    'points': <Map<String, Object?>>[
      for (int i = 0; i < values.length; i++)
        <String, Object?>{
          'lat': 39.1 + i * 0.002,
          'lng': -77.9 + (i.isEven ? 0 : 0.003),
          'elapsed_s': elapsed[i],
          'value': values[i],
        },
    ],
  };
}

/// The trace endpoint's `channels=` response for the same drive: speed and
/// both G channels on one set of points, plus an engine channel that only
/// reads on the last two.
Map<String, Object?> driveMultiTraceJson({
  List<String> channels = const <String>[
    'speed',
    'lat_g',
    'long_g',
    'obd:Engine RPM',
  ],
}) {
  const List<double> elapsed = <double>[0, 60, 120, 600];
  const Map<String, List<double?>> series = <String, List<double?>>{
    'speed': <double?>[0, 40, 74, 30],
    'lat_g': <double?>[0, 0.3, 0.6, 0.1],
    'long_g': <double?>[0, 0.2, -0.4, 0],
    'obd:Engine RPM': <double?>[null, null, 4200, 2100],
  };
  return <String, Object?>{
    'session_id': sessionId,
    'channels': <Map<String, Object?>>[
      for (final String id in channels)
        <String, Object?>{'id': id, 'unit': '', 'min': 0, 'max': 1},
    ],
    'points': <Map<String, Object?>>[
      for (int i = 0; i < elapsed.length; i++)
        <String, Object?>{
          'lat': 39.1 + i * 0.002,
          'lng': -77.9 + (i.isEven ? 0 : 0.003),
          'elapsed_s': elapsed[i] + 30,
          'values': <double?>[for (final String id in channels) series[id]![i]],
        },
    ],
  };
}

/// One personal best, with the names joined in the way `/me/bests` sends them.
Map<String, Object?> personalBestJson({
  String id = 'pb-1',
  bool withVehicle = true,
}) {
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'track_config_id': trackConfigId,
    if (withVehicle) ...<String, Object?>{
      'vehicle_id': 'vehicle-1',
      'vehicle_name': 'Miata',
    },
    'lap_id': 'lap-7',
    'session_id': sessionId,
    'duration_ms': 88_412,
    'lap_number': 7,
    'achieved_at': DateTime.utc(2026, 8, 14, 15, 2).toIso8601String(),
    'track_id': 'track-1',
    'track_name': 'Summit Point',
    'config_name': 'Main Circuit',
  };
}

/// A progression with two sessions, so `improvement_ms` has a meaning.
Map<String, Object?> progressJson() {
  return <String, Object?>{
    'track_config_id': trackConfigId,
    'personal_best_ms': 88_412,
    'improvement_ms': 1240,
    'points': <Map<String, Object?>>[
      <String, Object?>{
        'session_id': 'session-a',
        'session_date': DateTime.utc(2026, 5, 2).toIso8601String(),
        'best_lap_ms': 89_652,
        'lap_id': 'lap-a',
        'clean_lap_count': 8,
      },
      <String, Object?>{
        'session_id': sessionId,
        'session_date': DateTime.utc(2026, 7, 20).toIso8601String(),
        'best_lap_ms': 88_412,
        'lap_id': 'lap-7',
        'clean_lap_count': 6,
      },
    ],
  };
}

/// The `202` body while a summary is still computing — none of a real
/// summary's fields, on purpose.
///
/// `status` is the compatibility field and says "computing" whatever actually
/// happened, including a failure; `summary_status` is the one that tells the
/// truth. Both are here because the wire sends both.
Map<String, Object?> summaryComputingJson({
  String summaryStatus = 'processing',
  int attempts = 0,
}) {
  return <String, Object?>{
    'status': 'computing',
    'summary_status': summaryStatus,
    'attempts': attempts,
    'max_attempts': 3,
  };
}

/// A lap, including the out-lap convention (`lap_number == 0`).
Map<String, Object?> lapJson({
  required int lapNumber,
  required String id,
  int? durationMs,
  DateTime? startedAt,
  String? quality,
  String? qualityReason,
}) {
  final DateTime start = startedAt ?? DateTime.utc(2026, 7, 20, 14);
  return <String, Object?>{
    'id': id,
    'session_id': sessionId,
    'lap_number': lapNumber,
    // Omitted rather than defaulted when the caller says nothing: an older
    // Perseus does not send the column at all, and the parser must read that
    // as `unclassified` rather than as clean.
    'quality': ?quality,
    'quality_reason': ?qualityReason,
    'started_at': start.toIso8601String(),
    if (durationMs != null) ...<String, Object?>{
      'ended_at': start
          .add(Duration(milliseconds: durationMs))
          .toIso8601String(),
      'duration_ms': durationMs,
    },
    'created_at': start.toIso8601String(),
  };
}

/// A telemetry sample. Every float is present, matching the wire model.
Map<String, Object?> sampleJson({
  required double elapsedS,
  required double lat,
  required double lng,
  int? lapNumber,
  double speedMph = 60,
  double accelX = 0,
  double accelY = 0,
  double accelZ = 1,
  Map<String, Object?>? obd,
}) {
  return <String, Object?>{
    // Distinct per lap as well as per elapsed time — two fixtures a second
    // apart on different laps must not collide on id the way two rows with
    // the same (lap, elapsed) pair legitimately could.
    'id': 'sample-${lapNumber ?? 'x'}-$elapsedS',
    'session_id': sessionId,
    'lap_number': ?lapNumber,
    'elapsed_s': elapsedS,
    'gps_update': true,
    'gps_delay_s': 0.05,
    'accuracy_m': 3.0,
    'lat': lat,
    'lng': lng,
    'altitude_m': 120.0,
    'speed_mph': speedMph,
    'heading': 90.0,
    'accel_x': accelX,
    'accel_y': accelY,
    'accel_z': accelZ,
    'obd_update': obd != null,
    'obd': ?obd,
    'recorded_at': DateTime.utc(2026, 7, 20, 14).toIso8601String(),
  };
}

ApiSession session({
  String id = sessionId,
  String? configId = trackConfigId,
  String status = 'closed',
}) => ApiSession.fromJson(
  sessionJson(id: id, trackConfigId: configId, status: status),
);

ApiSessionSummary summary({String id = sessionId}) =>
    ApiSessionSummary.fromJson(summaryJson(id: id));

/// `GET /api/v1/sessions/changes`.
Map<String, Object?> sessionChangesJson({
  List<Map<String, Object?>> sessions = const <Map<String, Object?>>[],
  List<String> deleted = const <String>[],
  DateTime? serverTime,
  bool resyncRequired = false,
  String? nextCursor,
}) {
  return <String, Object?>{
    'resync_required': resyncRequired,
    'next_cursor': ?nextCursor,
    'server_time': (serverTime ?? DateTime.utc(2026, 10)).toIso8601String(),
    'sessions': sessions,
    'deleted_ids': deleted,
  };
}
