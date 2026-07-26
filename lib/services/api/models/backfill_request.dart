import 'package:flutter/foundation.dart';

import '../../database/recorded_session.dart';

/// The body of `POST /api/v1/sessions/backfill`.
///
/// **The first request DTO in the app.** Every other model here is
/// `fromJson`-only, because until now the client only ever read from Perseus.
/// Reusing `ApiTelemetrySample` was tempting and wrong: it models what the
/// server sends back, which has an id, a session id and a lap id that a
/// device uploading a session cannot know.
@immutable
class BackfillRequest {
  BackfillRequest({
    required this.trackConfigId,
    required this.startedAt,
    required this.endedAt,
    required List<RecordedSample> samples,
  }) : samples = _sortedByRecordedAt(samples);

  /// Builds the payload for a finished local recording.
  factory BackfillRequest.fromRecording({
    required RecordedSession recording,
    required List<RecordedSample> samples,
    required DateTime endedAt,
  }) {
    return BackfillRequest(
      trackConfigId: recording.trackConfigId,
      startedAt: recording.startedAt,
      endedAt: recording.endedAt ?? endedAt,
      samples: samples,
    );
  }

  /// Nullable on the wire: the server accepts a session with no configuration.
  final String? trackConfigId;
  final DateTime startedAt;
  final DateTime endedAt;

  /// Always ascending by [RecordedSample.recordedAt].
  ///
  /// Not a tidiness preference. The server takes each lap's start time from
  /// whichever sample carrying that lap number appears **first in this array**
  /// — not the earliest by timestamp — so an unsorted payload yields wrong
  /// `duration_ms` on every lap, silently, with a 201 to say it went fine.
  final List<RecordedSample> samples;

  /// The smallest `elapsed_s` the server will accept.
  ///
  /// `IngestSampleInput.ElapsedS` is a `float64` tagged `binding:"required"`,
  /// and Go's validator treats a required numeric zero as absent. One sample
  /// at exactly `0.0` fails the whole upload with `400 {"error":"invalid
  /// payload"}` and no indication which field was at fault.
  static const double minimumElapsedSeconds = 0.001;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      if (trackConfigId != null) 'track_config_id': trackConfigId,
      'started_at': startedAt.toUtc().toIso8601String(),
      'ended_at': endedAt.toUtc().toIso8601String(),
      'samples': <Map<String, Object?>>[
        for (final RecordedSample sample in samples) _sampleJson(sample),
      ],
    };
  }

  static Map<String, Object?> _sampleJson(RecordedSample sample) {
    return <String, Object?>{
      'elapsed_s': sample.elapsedS < minimumElapsedSeconds
          ? minimumElapsedSeconds
          : sample.elapsedS,
      'lap_number': sample.lapNumber,
      // Every fix here came from the location provider, so this is always
      // true — the field exists because the MQTT path can send an OBD-only
      // sample with no new position.
      'gps_update': true,
      'gps_delay_s': 0,
      'accuracy_m': sample.accuracyM,
      'lat': sample.lat,
      'lng': sample.lng,
      'altitude_m': sample.altitudeM,
      'speed_mph': sample.speedMph,
      'heading': sample.heading,
      'accel_x': sample.accelX,
      'accel_y': sample.accelY,
      'accel_z': sample.accelZ,
      'obd_update': false,
      'recorded_at': sample.recordedAt.toUtc().toIso8601String(),
    };
  }

  static List<RecordedSample> _sortedByRecordedAt(
    List<RecordedSample> samples,
  ) {
    return List<RecordedSample>.of(samples)..sort(
      (RecordedSample a, RecordedSample b) =>
          a.recordedAt.compareTo(b.recordedAt),
    );
  }
}
