import 'package:orion/services/api/models/api_session.dart';

/// Session/lap/telemetry fixtures shaped from Perseus' actual models
/// (`internal/model/model.go:338-477`), not guessed — there is no seed
/// migration for telemetry the way there is for tracks, since sessions are
/// created at runtime by the MQTT worker, so these are built by hand instead
/// of lifted from a fixture file.
const String sessionId = 'b4b6b6a0-2f2e-4f0c-9b0e-1a2b3c4d5e6f';
const String trackConfigId = 'summit-point-club';

/// A closed session with a resolvable track config.
Map<String, Object?> sessionJson({
  String id = sessionId,
  String? trackConfigId = trackConfigId,
  String status = 'closed',
  DateTime? startedAt,
  DateTime? endedAt,
}) {
  final DateTime start = startedAt ?? DateTime.utc(2026, 7, 20, 14);
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    if (trackConfigId != null) 'track_config_id': trackConfigId,
    'status': status,
    'started_at': start.toIso8601String(),
    if (endedAt != null || status == 'closed' || status == 'historical')
      'ended_at': (endedAt ?? start.add(const Duration(minutes: 22)))
          .toIso8601String(),
    'created_at': start.toIso8601String(),
    'updated_at': start.toIso8601String(),
    'deleted': false,
  };
}

/// A fully-scored summary — every field present.
Map<String, Object?> summaryJson({String id = sessionId}) {
  return <String, Object?>{
    'id': 'summary-$id',
    'session_id': id,
    'best_lap_ms': 88412,
    'avg_lap_ms': 90105,
    'lap_count': 8,
    'total_time_ms': 721_840,
    'top_speed_mph': 118.4,
    'top_accel_g': 1.32,
    'sector_times_ms': null, // never populated server-side; must be ignored
    'score_overall': 7.6,
    'score_performance': 8.1,
    'score_consistency': 7.9,
    'score_handling': 6.8,
    'computed_at': DateTime.utc(2026, 7, 20, 14, 30).toIso8601String(),
  };
}

/// The `202` body while a summary is still computing — none of a real
/// summary's fields, on purpose.
const Map<String, Object?> summaryComputingJson = <String, Object?>{
  'status': 'computing',
};

/// A lap, including the out-lap convention (`lap_number == 0`).
Map<String, Object?> lapJson({
  required int lapNumber,
  required String id,
  int? durationMs,
  DateTime? startedAt,
}) {
  final DateTime start = startedAt ?? DateTime.utc(2026, 7, 20, 14);
  return <String, Object?>{
    'id': id,
    'session_id': sessionId,
    'lap_number': lapNumber,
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
    if (lapNumber != null) 'lap_number': lapNumber,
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
    if (obd != null) 'obd': obd,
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
