import 'package:flutter/foundation.dart';

import '../../core/units/geo_point.dart';
import '../api/models/api_session.dart';

/// Where a recording is on its way to the server.
///
/// Stored by name, and read back tolerantly, so a state added by a later build
/// doesn't crash an older one.
enum RecordingUploadState {
  /// Still being written to by a running session.
  recording,

  /// Finished and waiting for a network. The normal state at a track.
  pending,

  /// A request is in flight. Nothing else may start a second one.
  uploading,

  /// Accepted by the server, but not yet synced back to this device.
  ///
  /// A real state with a real duration, not a bookkeeping flicker: the row is
  /// kept — and shown as a session still processing — until a session sync
  /// succeeds and the server's own copy arrives. Deleting at the moment of
  /// upload instead would make the session exist nowhere for the length of a
  /// round trip. It is never uploaded again, because the server already has
  /// it.
  uploaded,

  /// Rejected in a way that retrying cannot fix — a malformed payload, or one
  /// the server refuses outright.
  ///
  /// Every recoverable failure, including a timeout, goes back to [pending]
  /// and retries on its own: each upload carries an id the server recognises,
  /// so a repeat returns the original session rather than creating a second.
  /// Reaching this state means something is genuinely wrong and worth a human
  /// deciding whether to retry or discard.
  failed;

  static RecordingUploadState fromName(String? value) {
    for (final RecordingUploadState state in RecordingUploadState.values) {
      if (state.name == value) return state;
    }
    // An unrecognised state is safest read as "needs a human": it will not be
    // uploaded automatically and cannot silently duplicate anything.
    return RecordingUploadState.failed;
  }

  bool get isFinished =>
      this != RecordingUploadState.recording &&
      this != RecordingUploadState.uploading;
}

/// A session recorded on this device, as the app holds it.
@immutable
class RecordedSession {
  const RecordedSession({
    required this.id,
    required this.startedAt,
    required this.uploadState,
    required this.createdAt,
    required this.sessionType,
    this.trackConfigId,
    this.endedAt,
    this.remoteSessionId,
    this.failureMessage,
    this.sampleCount = 0,
    this.lapCount = 0,
  });

  final String id;
  final String? trackConfigId;

  /// The discipline the driver chose before arming the timer.
  ///
  /// Not nullable, unlike [trackConfigId]. A missing track is a real state —
  /// the driver never picked one — but a session always had a type, because
  /// nothing can start recording without one being chosen first. Rows written
  /// before the column existed read back as [SessionType.circuit], which is
  /// what they were.
  final SessionType sessionType;

  final DateTime startedAt;

  /// Null while recording, or if the app died mid-session.
  final DateTime? endedAt;

  final RecordingUploadState uploadState;
  final String? remoteSessionId;
  final String? failureMessage;
  final DateTime createdAt;

  /// Filled by the queries that join the sample table; zero elsewhere rather
  /// than nullable, since "no samples yet" and "didn't ask" mean the same
  /// thing to every caller.
  final int sampleCount;

  /// Completed racing laps — the out-lap is excluded, matching how the
  /// backend scores.
  final int lapCount;

  /// A recording the app died in the middle of. Its samples are still worth
  /// uploading: an interrupted session is a real drive.
  bool get isInterrupted =>
      endedAt == null && uploadState == RecordingUploadState.recording;

  Duration? get duration => endedAt?.difference(startedAt);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is RecordedSession && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One lap, as the on-device timer measured it.
///
/// **The device is the authority on lap timing, not the server.** Perseus can
/// only reconstruct a lap from the samples it was sent — `MIN(recorded_at)` to
/// `MAX(recorded_at)` — which throws away the gap between a lap's last sample
/// and the next lap's first, and cannot tell a lap that crossed the line from
/// one that merely stopped recording. Both answers are wrong in the same
/// direction: too short. The second is the dangerous one, because a truncated
/// in-lap wins the best-lap comparison and becomes the benchmark every later
/// session at that track is scored against.
///
/// Only [LapCrossingDetector] knows the difference, so these rows are written
/// as the laps happen and uploaded alongside the samples.
@immutable
class RecordedLap {
  const RecordedLap({
    required this.lapNumber,
    required this.startedAt,
    this.endedAt,
    this.durationMs,
  });

  /// `0` is the out-lap, matching [RecordedSample.lapNumber] and the backend's
  /// own convention. The server pairs the two by this number.
  final int lapNumber;

  /// For lap 0 the instant the driver armed the timer; for every other lap the
  /// interpolated instant of the crossing that opened it.
  final DateTime startedAt;

  /// Null when the lap never crossed the line — the drive back to the pits.
  ///
  /// **A lap is closed by a crossing and by nothing else.** Stopping the
  /// recorder does not close the lap that was running, because the driver did
  /// not finish it, and reporting it closed is precisely how a 40-second
  /// half-lap becomes a personal best.
  final DateTime? endedAt;

  /// The interval the timer measured, and the number the driver was shown.
  ///
  /// Sent rather than left to the server to subtract [startedAt] from
  /// [endedAt]: a duration measured on-device survives a clock the absolute
  /// timestamps do not. Null exactly when [endedAt] is — the server rejects a
  /// duration on a lap that never ended.
  final int? durationMs;

  bool get isClosed => endedAt != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecordedLap &&
          other.lapNumber == lapNumber &&
          other.startedAt == startedAt &&
          other.endedAt == endedAt &&
          other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(lapNumber, startedAt, endedAt, durationMs);

  @override
  String toString() =>
      'RecordedLap($lapNumber, ${startedAt.toIso8601String()} → '
      '${endedAt?.toIso8601String() ?? 'open'}, ${durationMs ?? '-'} ms)';
}

/// One recorded GPS fix.
@immutable
class RecordedSample {
  const RecordedSample({
    required this.lapNumber,
    required this.elapsedS,
    required this.lat,
    required this.lng,
    required this.recordedAt,
    this.accuracyM = 0,
    this.altitudeM = 0,
    this.speedMph = 0,
    this.heading = 0,
    this.accelX = 0,
    this.accelY = 0,
    this.accelZ = 1,
    this.obd,
    this.obdUpdate = false,
  });

  /// `0` is the out-lap.
  final int lapNumber;
  final double elapsedS;
  final double lat;
  final double lng;
  final double accuracyM;
  final double altitudeM;
  final double speedMph;
  final double heading;

  /// Derived, not measured — see `derived_acceleration.dart`.
  final double accelX;
  final double accelY;
  final double accelZ;

  /// Engine channels, keyed by the name they will carry into the export.
  ///
  /// **Null on most samples, and that is intentional.** An OBD adapter answers
  /// a few times a second across every channel put together, so it is set only
  /// on the sample where a fresh reading landed. Repeating the last known
  /// values on every sample would say nothing new and would make [obdUpdate] a
  /// constant.
  final Map<String, double>? obd;

  /// Whether [obd] carries a reading this sample did not already have.
  final bool obdUpdate;

  final DateTime recordedAt;

  GeoPoint get position => GeoPoint(latitude: lat, longitude: lng);

  RecordedSample withObd(Map<String, double> obd) => RecordedSample(
    lapNumber: lapNumber,
    elapsedS: elapsedS,
    lat: lat,
    lng: lng,
    recordedAt: recordedAt,
    accuracyM: accuracyM,
    altitudeM: altitudeM,
    speedMph: speedMph,
    heading: heading,
    accelX: accelX,
    accelY: accelY,
    accelZ: accelZ,
    obd: obd,
    obdUpdate: obdUpdate,
  );
}
