import 'package:flutter/foundation.dart';

import '../../core/units/geo_point.dart';
import '../../core/units/lap_time.dart';
import '../api/models/api_session.dart';
import '../api/models/session_scoring.dart';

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
///
/// **A null score stays null all the way through this layer.** There is no
/// `?? 0` and no `?? 5.0` anywhere between the wire and the widget, because
/// the cache is exactly where a fabricated default would become invisible —
/// the screen would read a real number out of the database and have no way
/// left to know it was invented.
@immutable
class StoredSessionSummary {
  const StoredSessionSummary({
    this.bestLapMs,
    this.avgLapMs,
    this.lapCount,
    this.totalTimeMs,
    this.topSpeedMph,
    this.topAccelG,
    this.totalDistanceM,
    this.scoreVersion,
    this.scorePace,
    this.scoreConsistency,
    this.scoreControl,
    this.scoreImprovement,
    this.scoreOverall,
    this.scoreConfidence,
    this.scoreReasons = const ScoreReasons.empty(),
    this.paceReferenceMs,
    this.paceReferenceSource,
    this.theoreticalBestMs,
    this.cleanLapCount,
    this.segmentCount,
    this.segmentSource,
    this.cornerCount,
    this.computedAt,
  });

  final int? bestLapMs;
  final int? avgLapMs;
  final int? lapCount;
  final int? totalTimeMs;
  final double? topSpeedMph;
  final double? topAccelG;

  /// Ground covered. The headline a free drive has instead of a lap time.
  final double? totalDistanceM;

  /// 1 legacy · 2 v1.5 · 3 v2. Older rows keep their generation — they were
  /// never backfilled — so this is how a screen tells a v2 null-with-a-reason
  /// from a v1 fabricated 5.0.
  final int? scoreVersion;

  final double? scorePace;
  final double? scoreConsistency;
  final double? scoreControl;
  final double? scoreImprovement;
  final double? scoreOverall;
  final double? scoreConfidence;
  final ScoreReasons scoreReasons;

  final int? paceReferenceMs;
  final PaceReferenceSource? paceReferenceSource;

  final int? theoreticalBestMs;
  final int? cleanLapCount;
  final int? segmentCount;
  final SegmentSource? segmentSource;
  final int? cornerCount;

  final DateTime? computedAt;

  LapTime? get bestLap =>
      bestLapMs == null ? null : LapTime.fromMilliseconds(bestLapMs!);

  LapTime? get avgLap =>
      avgLapMs == null ? null : LapTime.fromMilliseconds(avgLapMs!);

  LapTime? get totalTime =>
      totalTimeMs == null ? null : LapTime.fromMilliseconds(totalTimeMs!);

  /// The lap the segments say was there. Only rendered when non-null — a
  /// configuration without segment geometry has no theoretical best, and
  /// inventing one from the best lap would just restate it.
  LapTime? get theoreticalBest => theoreticalBestMs == null
      ? null
      : LapTime.fromMilliseconds(theoreticalBestMs!);

  /// The benchmark Pace was scored against.
  LapTime? get paceReference => paceReferenceMs == null
      ? null
      : LapTime.fromMilliseconds(paceReferenceMs!);

  /// One of the four sub-scores, or the overall, by name.
  double? score(SessionScore score) => switch (score) {
    SessionScore.pace => scorePace,
    SessionScore.consistency => scoreConsistency,
    SessionScore.control => scoreControl,
    SessionScore.improvement => scoreImprovement,
    SessionScore.overall => scoreOverall,
  };

  /// A session with no laps at all — a free drive, which gets its own card
  /// rather than a scorecard with three empty slots.
  bool get isFreeDrive => scoreReasons.isFreeDrive;

  /// Whether anything in the score block is worth drawing. False for a summary
  /// computed before there was anything to score, where the four slots and a
  /// confidence figure would be five ways of saying nothing.
  bool get hasAnyScore =>
      SessionScore.values.any((SessionScore s) => score(s) != null);

  /// The gap between the lap driven and the lap available, in milliseconds.
  /// Null unless both halves exist.
  int? get timeLeftOnTableMs {
    final int? theoretical = theoreticalBestMs;
    final int? best = bestLapMs;
    if (theoretical == null || best == null) return null;
    return best - theoretical;
  }

  /// [timeLeftOnTableMs] as a duration, for the summary's headline pairing.
  LapTime? get timeLeftOnTable {
    final int? gap = timeLeftOnTableMs;
    return gap == null ? null : LapTime.fromMilliseconds(gap);
  }
}

/// One lap, as held locally.
@immutable
class StoredLap {
  const StoredLap({
    required this.id,
    required this.sessionId,
    required this.lapNumber,
    this.quality = LapQuality.unclassified,
    this.qualityReason,
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.createdAt,
  });

  final String id;
  final String sessionId;
  final int lapNumber;

  /// What the classifier made of this lap. Defaults to
  /// [LapQuality.unclassified] — never to clean — so a lap synced before the
  /// column existed reads as *not yet judged*, which is what it is.
  final LapQuality quality;

  /// The server's English sentence behind [quality], shown on tap.
  final String? qualityReason;

  final DateTime? startedAt;

  /// Null until the lap closes.
  final DateTime? endedAt;
  final int? durationMs;
  final DateTime? createdAt;

  /// The `lapNumber == 0` convention, kept for sessions that predate
  /// [quality]. Anything comparative should ask [quality] instead: an out-lap
  /// is only one of six ways a lap fails to be clean.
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
