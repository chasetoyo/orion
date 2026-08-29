import 'package:flutter/foundation.dart';

import '../../core/units/geo_point.dart';
import '../../core/units/lap_time.dart';
import '../api/models/api_session.dart';

/// A session as the app holds it — read from the local database, not the
/// wire, with [trackName]/[configName] already resolved through the local
/// track cache and [summary] already joined in.
///
/// Deliberately free of both `drift` and the API models except for the
/// tolerant [SessionStatus] enum, matching how [StoredTrack] holds [TrackType].
@immutable
class StoredSession {
  const StoredSession({
    required this.id,
    required this.userId,
    this.trackConfigId,
    this.status,
    this.sessionType,
    this.startedAt,
    this.endedAt,
    this.createdAt,
    this.updatedAt,
    this.trackName,
    this.configName,
    this.summary,
  });

  final String id;
  final String userId;
  final String? trackConfigId;
  final SessionStatus? status;

  /// Nullable here where it is required on a local recording: this side is a
  /// cache of a server row, and a session synced down by a build that predates
  /// the column — or from a Perseus that omitted it — has nothing to say. A
  /// screen reading this treats null as "assume laps", which is how every
  /// session behaved before the field existed.
  final SessionType? sessionType;

  /// Whether this session was driven with lap timing at all. Null reads as
  /// yes — see [sessionType].
  bool get timesLaps => sessionType?.timesLaps ?? true;

  final DateTime? startedAt;

  /// Null while the session is still open.
  final DateTime? endedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Resolved locally through `trackConfigId → TrackConfigRows → TrackRows`,
  /// never a network call. Null when there's no config, the config isn't
  /// cached yet, or the config's own track is missing — three independent
  /// misses, each yielding an unknown-track row rather than dropping it.
  final String? trackName;
  final String? configName;

  final StoredSessionSummary? summary;

  bool get hasSummary => summary != null;

  bool get isOpen => endedAt == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredSession && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// The locally cached view of `ApiSessionSummary`. Every field nullable, same
/// reasoning as the API model: a summary that's half-missing should degrade a
/// stat tile, not the row.
@immutable
class StoredSessionSummary {
  const StoredSessionSummary({
    this.bestLapMs,
    this.avgLapMs,
    this.lapCount,
    this.totalTimeMs,
    this.topSpeedMph,
    this.topAccelG,
    this.scoreOverall,
    this.scorePerformance,
    this.scoreConsistency,
    this.scoreHandling,
    this.computedAt,
  });

  final int? bestLapMs;
  final int? avgLapMs;
  final int? lapCount;
  final int? totalTimeMs;
  final double? topSpeedMph;
  final double? topAccelG;
  final double? scoreOverall;
  final double? scorePerformance;
  final double? scoreConsistency;
  final double? scoreHandling;
  final DateTime? computedAt;

  LapTime? get bestLap =>
      bestLapMs == null ? null : LapTime.fromMilliseconds(bestLapMs!);

  LapTime? get avgLap =>
      avgLapMs == null ? null : LapTime.fromMilliseconds(avgLapMs!);

  LapTime? get totalTime =>
      totalTimeMs == null ? null : LapTime.fromMilliseconds(totalTimeMs!);
}

/// One lap, as held locally.
@immutable
class StoredLap {
  const StoredLap({
    required this.id,
    required this.sessionId,
    required this.lapNumber,
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.createdAt,
  });

  final String id;
  final String sessionId;
  final int lapNumber;
  final DateTime? startedAt;

  /// Null until the lap closes.
  final DateTime? endedAt;
  final int? durationMs;
  final DateTime? createdAt;

  /// The out-lap: excluded from best/worst/optimal, matching how the backend
  /// scores a session.
  bool get isOutLap => lapNumber == 0;

  bool get isClosed => durationMs != null;

  LapTime? get duration =>
      durationMs == null ? null : LapTime.fromMilliseconds(durationMs!);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredLap && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One telemetry sample, as held locally.
@immutable
class StoredSample {
  const StoredSample({
    required this.id,
    required this.sessionId,
    required this.elapsedS,
    required this.lat,
    required this.lng,
    this.lapId,
    this.lapNumber,
    this.gpsUpdate = false,
    this.gpsDelaySeconds = 0,
    this.accuracyM = 0,
    this.altitudeM = 0,
    this.speedMph = 0,
    this.heading = 0,
    this.accelX = 0,
    this.accelY = 0,
    this.accelZ = 0,
    this.obdUpdate = false,
    this.obd,
    this.recordedAt,
  });

  final String id;
  final String sessionId;
  final String? lapId;
  final int? lapNumber;
  final double elapsedS;
  final bool gpsUpdate;
  final double gpsDelaySeconds;
  final double accuracyM;
  final double lat;
  final double lng;
  final double altitudeM;
  final double speedMph;
  final double heading;

  /// Longitudinal G — braking and acceleration.
  final double accelX;

  /// Lateral G — cornering. The input to the racing-line colouring and the
  /// max-lateral-G stat, neither of which the summary carries.
  final double accelY;

  /// Vertical G, includes gravity.
  final double accelZ;
  final bool obdUpdate;

  /// Engine channels for this sample, or null when it carried no fresh
  /// reading. Sparse by design — see `fillObdForward` for the carry-forward
  /// playback needs.
  final Map<String, double>? obd;

  final DateTime? recordedAt;

  GeoPoint get position => GeoPoint(latitude: lat, longitude: lng);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredSample && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
