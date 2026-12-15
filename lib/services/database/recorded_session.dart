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
}
