import 'package:orion/features/sessions/application/saved_session_data.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';

/// Puts laps and telemetry on the phone the way a fetch would, and reads them
/// back.
extension SavedSessionSeeds on SessionStore {
  Future<void> seedLaps(String sessionId, List<ApiLap> laps) =>
      _save(sessionId, lapsPiece.key, <Object?>[
        for (final ApiLap lap in laps)
          <String, Object?>{
            'id': lap.id,
            'session_id': sessionId,
            'lap_number': lap.lapNumber,
            'quality': lap.quality.apiValue,
            'quality_reason': lap.qualityReason,
            'quality_reason_code': lap.invalidReason?.apiValue,
            'started_at': lap.startedAt?.toUtc().toIso8601String(),
            'ended_at': lap.endedAt?.toUtc().toIso8601String(),
            'duration_ms': lap.durationMs,
            'created_at': lap.createdAt?.toUtc().toIso8601String(),
          },
      ]);

  /// Adds one lap's samples to whatever telemetry is already saved.
  Future<void> seedSamples(
    String sessionId,
    int lapNumber,
    List<ApiTelemetrySample> samples,
  ) async {
    final Object? saved = (await savedResponse(
      sessionId,
      telemetryPiece.key,
    ))?.body;
    await _save(
      sessionId,
      telemetryPiece.key,
      telemetryColumnsJson(
        samples,
        lapNumber: lapNumber,
        onto: saved as Map<String, Object?>?,
      ),
    );
  }

  Future<List<StoredLap>> savedLaps(String sessionId) async {
    final SavedResponse? saved = await savedResponse(sessionId, lapsPiece.key);
    return saved == null
        ? const <StoredLap>[]
        : lapsPiece.decode(sessionId, saved.body);
  }

  Future<void> _save(String sessionId, String key, Object? body) async =>
      saveResponse(
        sessionId,
        key,
        body,
        computedAt: (await sessionById(sessionId))?.summary?.computedAt,
      );
}

/// `model.SampleColumnsResponse`, built from the row form the fixtures use.
Map<String, Object?> telemetryColumnsJson(
  List<ApiTelemetrySample> samples, {
  int? lapNumber,
  Map<String, Object?>? onto,
}) {
  List<Object?> column(
    String key,
    Object? Function(ApiTelemetrySample s) read,
  ) => <Object?>[...?onto?[key] as List<Object?>?, ...samples.map(read)];

  final Map<String, Object?> earlierObd =
      onto?['obd'] as Map<String, Object?>? ?? const <String, Object?>{};
  final int earlier = (onto?['elapsed_s'] as List<Object?>?)?.length ?? 0;
  final Set<String> channels = <String>{
    ...earlierObd.keys,
    for (final ApiTelemetrySample s in samples) ...s.obd.keys,
  };
  return <String, Object?>{
    'elapsed_s': column('elapsed_s', (ApiTelemetrySample s) => s.elapsedS),
    'lap_number': column(
      'lap_number',
      (ApiTelemetrySample s) => lapNumber ?? s.lapNumber,
    ),
    'gps_update': column('gps_update', (ApiTelemetrySample s) => s.gpsUpdate),
    'accuracy_m': column('accuracy_m', (ApiTelemetrySample s) => s.accuracyM),
    'lat': column('lat', (ApiTelemetrySample s) => s.lat),
    'lng': column('lng', (ApiTelemetrySample s) => s.lng),
    'altitude_m': column('altitude_m', (ApiTelemetrySample s) => s.altitudeM),
    'speed_mph': column('speed_mph', (ApiTelemetrySample s) => s.speedMph),
    'heading': column('heading', (ApiTelemetrySample s) => s.heading),
    'accel_x': column('accel_x', (ApiTelemetrySample s) => s.accelX),
    'accel_y': column('accel_y', (ApiTelemetrySample s) => s.accelY),
    'accel_z': column('accel_z', (ApiTelemetrySample s) => s.accelZ),
    'obd': <String, Object?>{
      for (final String channel in channels)
        channel: <Object?>[
          ...?earlierObd[channel] as List<Object?>?,
          if (earlierObd[channel] == null)
            for (int i = 0; i < earlier; i++) null,
          for (final ApiTelemetrySample s in samples) s.obd[channel],
        ],
    },
  };
}
