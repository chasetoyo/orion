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
    List<RecordedLap> laps = const <RecordedLap>[],
  }) : samples = _sortedByRecordedAt(samples),
       laps = _sendable(laps);

  /// Builds the payload for a finished local recording.
  factory BackfillRequest.fromRecording({
    required RecordedSession recording,
    required List<RecordedSample> samples,
    required DateTime endedAt,
    List<RecordedLap> laps = const <RecordedLap>[],
  }) {
    return BackfillRequest(
      uploadId: recording.id,
      trackConfigId: recording.trackConfigId,
      sessionType: recording.sessionType,
      startedAt: recording.startedAt,
      endedAt: recording.endedAt ?? endedAt,
      samples: samples,
      laps: laps,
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

  /// The device's own lap timing, ascending by lap number, or empty to let the
  /// server fall back to deriving it from the samples.
  ///
  /// **This is the app correcting the server about the driver's lap times.**
  /// Perseus reconstructs a lap as `MIN(recorded_at)` to `MAX(recorded_at)`
  /// over the samples carrying that lap number, which loses the gap between
  /// one lap's last sample and the next lap's first — real time on the lap,
  /// up to 100 ms of it at 10 Hz, always missing in the same direction. Worse,
  /// it cannot see that the last lap was abandoned halfway: it closes the
  /// in-lap from its own samples, the result is *shorter* than a real lap, so
  /// the outlier fence — an upper bound — waves it through and a half-lap
  /// becomes the personal best that every later session at the track is
  /// scored against.
  ///
  /// Empty is a supported, unremarkable state, not a failure: a recording made
  /// before the device kept its laps has none to send, and the upload behaves
  /// exactly as it did then. It is also where an array that would be rejected
  /// ends up — see [_sendable].
  final List<RecordedLap> laps;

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
      // Omitted rather than sent empty. The server reads `laps` only when the
      // upload completes, and this client sends the whole session in one
      // request — so this request is the final chunk. **If chunking ever
      // lands, this key belongs on the last chunk and nowhere else**: on any
      // other it is ignored, and split across several it is wrong.
      if (laps.isNotEmpty)
        'laps': <Map<String, Object?>>[
          for (final RecordedLap lap in laps) _lapJson(lap),
        ],
      'samples': <Map<String, Object?>>[
        for (final RecordedSample sample in samples) _sampleJson(sample),
      ],
    };
  }

  static Map<String, Object?> _lapJson(RecordedLap lap) {
    return <String, Object?>{
      'lap_number': lap.lapNumber,
      'started_at': lap.startedAt.toUtc().toIso8601String(),
      // Both omitted together on the in-lap, and that pairing is the contract:
      // the server rejects a duration with no end, and reads an absent end as
      // "this lap never crossed the line", which is exactly what it means.
      if (lap.endedAt != null)
        'ended_at': lap.endedAt!.toUtc().toIso8601String(),
      if (lap.durationMs != null) 'duration_ms': lap.durationMs,
    };
  }

  /// The laps as they will be sent, or empty if sending them would be a 400.
  ///
  /// **A rejected `laps` array rejects the entire upload**, and the recording
  /// lands in `failed`, where nothing retries it and the driver is left
  /// deciding whether to throw a day's driving away. Perseus is loud on
  /// purpose — a wrong lap time does not stay in its own session, it writes a
  /// personal best — and it is right to be. But the failure it is guarding
  /// against is bad lap *bookkeeping*, and the sane response to discovering
  /// our own bookkeeping is wrong is to send the samples without it, not to
  /// lose the drive: the server then derives the bounds itself, which is
  /// merely the imprecision that existed before any of this.
  ///
  /// So the server's rules are checked here first, and a violation downgrades
  /// the upload instead of failing it — loudly in debug, where it means a bug
  /// in the recorder that a retry will not fix.
  static List<RecordedLap> _sendable(List<RecordedLap> laps) {
    if (laps.isEmpty) return const <RecordedLap>[];

    final List<RecordedLap> sorted = List<RecordedLap>.of(laps)
      ..sort((RecordedLap a, RecordedLap b) => a.lapNumber - b.lapNumber);

    final String? rejection = _rejectionReason(sorted);
    if (rejection == null) return List<RecordedLap>.unmodifiable(sorted);

    debugPrint(
      'Orion: not sending lap timing, it would be rejected: $rejection',
    );
    return const <RecordedLap>[];
  }

  /// Why Perseus would 400 this array, or null if it would take it. Mirrors
  /// the documented validation one rule at a time, in its order.
  static String? _rejectionReason(List<RecordedLap> sorted) {
    int? unclosed;
    int? previousNumber;

    for (final RecordedLap lap in sorted) {
      if (lap.lapNumber < 0) {
        return 'lap_number ${lap.lapNumber} is negative';
      }
      if (lap.lapNumber == previousNumber) {
        return 'lap_number ${lap.lapNumber} appears twice';
      }
      previousNumber = lap.lapNumber;

      // An unclosed lap is the drive back to the pits, so it ends the
      // session. One before another lap means a crossing was mislabelled, and
      // honouring it would silently drop a real lap.
      if (unclosed != null) {
        return 'lap $unclosed is unclosed but is not the last lap';
      }

      final DateTime? endedAt = lap.endedAt;
      final int? durationMs = lap.durationMs;
      if (endedAt == null) {
        if (durationMs != null) {
          return 'lap ${lap.lapNumber}: duration_ms without ended_at';
        }
        unclosed = lap.lapNumber;
        continue;
      }

      if (endedAt.isBefore(lap.startedAt)) {
        return 'lap ${lap.lapNumber}: ended_at precedes started_at';
      }
      if (durationMs != null && durationMs <= 0) {
        return 'lap ${lap.lapNumber}: duration_ms must be positive';
      }
    }

    return null;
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
