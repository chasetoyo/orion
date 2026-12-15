import 'package:flutter/foundation.dart';

import '../../database/recorded_session.dart';
import 'api_session.dart';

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
    required this.uploadId,
    required this.trackConfigId,
    required this.sessionType,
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
      uploadId: recording.id,
      trackConfigId: recording.trackConfigId,
      sessionType: recording.sessionType,
      startedAt: recording.startedAt,
      endedAt: recording.endedAt ?? endedAt,
      samples: samples,
    );
  }

  /// Identifies this recording to the server, so a retry is not a second drive.
  ///
  /// The server's overlap check excludes `historical` sessions, so without this
  /// a re-POST after a timeout was indistinguishable from driving the track
  /// twice. With it the server returns the session it already created. The
  /// local recording id is a good key: unique per device, and the same across
  /// every attempt at the same recording.
  final String uploadId;

  /// Nullable on the wire: the server accepts a session with no configuration.
  final String? trackConfigId;

  /// **Required by the server, and independent of [trackConfigId].** Perseus
  /// 400s a backfill that omits it or sends a name it doesn't know, so this is
  /// non-nullable here rather than an optional key — a request that couldn't
  /// name its discipline shouldn't be constructible.
  final SessionType sessionType;
  final DateTime startedAt;
  final DateTime endedAt;

  /// Always ascending by [RecordedSample.recordedAt].
  ///
  /// Belt and braces rather than load-bearing, now. The server used to take a
  /// lap's start time from whichever sample carrying that lap number appeared
  /// first in this array, so an unsorted payload silently produced wrong
  /// `duration_ms` on every lap; it derives them from `recorded_at` since. The
  /// sort costs nothing and still guards anyone running an older Perseus.
  final List<RecordedSample> samples;

  /// A floor on `elapsed_s`, kept for older servers.
  ///
  /// `IngestSampleInput.ElapsedS` used to be tagged `binding:"required"`, and
  /// Go's validator reads a required numeric zero as absent — so a session's
  /// honest first sample failed the whole upload with `400
  /// {"error":"invalid payload"}` naming neither field nor sample. The tag is
  /// gone now. A millisecond of error on the out-lap's first sample changes
  /// nothing measurable, so this stays until older builds are out of service.
  static const double minimumElapsedSeconds = 0.001;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'upload_id': uploadId,
      if (trackConfigId != null) 'track_config_id': trackConfigId,
      // Always sent, never conditional: absent is a 400, not a default.
      'session_type': sessionType.apiValue,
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
      'obd_update': sample.obdUpdate,
      // Omitted rather than sent empty: Perseus writes the jsonb column only
      // when `len(inp.OBD) > 0`, so an empty map and an absent key mean the
      // same thing there and the smaller payload is free.
      if (sample.obd != null && sample.obd!.isNotEmpty) 'obd': sample.obd,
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
