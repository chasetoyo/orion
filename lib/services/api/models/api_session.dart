import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import 'json.dart';

/// `model.SessionStatus`.
enum SessionStatus {
  staging('staging'),
  active('active'),
  closed('closed'),
  historical('historical');

  const SessionStatus(this.apiValue);

  final String apiValue;

  /// Unrecognised values map to null rather than throwing, so a status added
  /// server-side doesn't break an older build.
  static SessionStatus? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final SessionStatus status in SessionStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }
}

/// `model.SessionType` — the discipline being driven, chosen by the driver
/// before the session starts rather than inferred from it afterwards.
///
/// **Not derivable from whether a track is attached.** The server keeps
/// `track_config_id` independent: a hill climb or a drag pass may reference a
/// configuration or may not, and a free drive is defined by carrying no
/// lap-timing expectation rather than by having no track. Guessing here would
/// mislabel every one of those, so the type is sent explicitly on the request
/// that creates the session.
enum SessionType {
  circuit('circuit'),
  hillClimb('hill_climb'),
  freeDrive('free_drive'),
  drag('drag');

  const SessionType(this.apiValue);

  final String apiValue;

  /// The disciplines a driver can actually pick in this build.
  ///
  /// **Deliberately narrower than [values].** Perseus defines four and this
  /// app still has to read all four — a session started on another client, or
  /// by a later build of this one, arrives with whatever type it was given and
  /// must display rather than crash. What Orion *offers* is the two that are
  /// genuinely different to drive: laps against a start line, or a drive that
  /// is simply recorded. Hill climb and drag need staging, a run counter and
  /// point-to-point splits before they would mean anything here, and a chip
  /// that starts an ordinary recording under a different name would be a
  /// promise the app doesn't keep.
  static const List<SessionType> selectable = <SessionType>[circuit, freeDrive];

  /// Whether this discipline has laps to time at all.
  ///
  /// Only a circuit does: the other three are point-to-point or open-ended, so
  /// there is no line to cross twice and every sample stays on lap 0. This is
  /// what lets the recorder skip the crossing detector, and what tells the
  /// summary screen a missing score is the answer rather than a delay.
  bool get timesLaps => this == SessionType.circuit;

  /// Unrecognised values map to null rather than throwing, so a discipline
  /// added server-side doesn't break an older build — same reasoning as
  /// [SessionStatus.fromApi].
  static SessionType? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final SessionType type in SessionType.values) {
      if (type.apiValue == normalized) return type;
    }
    return null;
  }

  /// Reads a stored name back, falling back to [circuit].
  ///
  /// Used where a value has to exist — a local recording, a remembered
  /// choice. Circuit is the safe default on both counts: it is what every
  /// session recorded before this field existed was, and it is the only
  /// discipline whose extra machinery is harmless when unused.
  static SessionType fromStored(String? value) =>
      fromApi(value) ?? SessionType.circuit;
}

/// `model.Session`.
///
/// There is no track name here, no best lap, no score — those all live on
/// [ApiSessionSummary], one call away. [trackConfigId] is nullable: the
/// session manager only tags a session with a config when GPS lands inside a
/// known track's bounds, and the column is `ON DELETE SET NULL`, so a config
/// deleted later orphans the session rather than the row disappearing.
@immutable
class ApiSession {
  const ApiSession({
    required this.id,
    required this.userId,
    this.trackConfigId,
    this.status,
    this.sessionType,
    this.startedAt,
    this.endedAt,
    this.createdAt,
    this.updatedAt,
  });

  factory ApiSession.fromJson(Map<String, Object?> json) {
    return ApiSession(
      id: json.string('id'),
      userId: json.string('user_id'),
      trackConfigId: json.stringOrNull('track_config_id'),
      status: SessionStatus.fromApi(json.stringOrNull('status')),
      sessionType: SessionType.fromApi(json.stringOrNull('session_type')),
      startedAt: json.dateTimeOrNull('started_at'),
      endedAt: json.dateTimeOrNull('ended_at'),
      createdAt: json.dateTimeOrNull('created_at'),
      updatedAt: json.dateTimeOrNull('updated_at'),
    );
  }

  final String id;
  final String userId;
  final String? trackConfigId;
  final SessionStatus? status;

  /// Sent on every session by a current Perseus, and modelled nullable
  /// anyway: Go omits zero values, this route is read by builds older than
  /// the column, and an unrecognised discipline reads as absent rather than
  /// throwing.
  final SessionType? sessionType;

  /// `started_at`/`created_at`/`updated_at` have no `omitempty` on the wire —
  /// they are always sent — but are modelled nullable anyway, matching the
  /// rest of this layer: a parser that trusts a guarantee it can't verify is
  /// one malformed response away from crashing the list.
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Null while the session is still `active`/`staging` — there is no
  /// wall-clock end yet.
  bool get isOpen => endedAt == null;
}

/// `model.SessionSummary` — the scored, aggregated view of a closed session.
///
/// Every field here is nullable in the wire model, including the four scores:
/// the server sets them unconditionally once a summary row exists, but
/// nothing stops a future response from omitting one, and a summary that's
/// half-missing should degrade a stat tile, not the whole screen.
///
/// `sector_times_ms` is deliberately not modelled: it exists in the schema and
/// is selected by the repository, but nothing in Perseus ever writes it, so it
/// is always null and its shape is undefined. Sector times are derived
/// client-side instead — see `lap_analysis.dart`.
@immutable
class ApiSessionSummary {
  const ApiSessionSummary({
    required this.id,
    required this.sessionId,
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

  factory ApiSessionSummary.fromJson(Map<String, Object?> json) {
    return ApiSessionSummary(
      id: json.string('id'),
      sessionId: json.string('session_id'),
      bestLapMs: json.integerOrNull('best_lap_ms'),
      avgLapMs: json.integerOrNull('avg_lap_ms'),
      lapCount: json.integerOrNull('lap_count'),
      totalTimeMs: json.integerOrNull('total_time_ms'),
      topSpeedMph: json.doubleOrNull('top_speed_mph'),
      topAccelG: json.doubleOrNull('top_accel_g'),
      scoreOverall: json.doubleOrNull('score_overall'),
      scorePerformance: json.doubleOrNull('score_performance'),
      scoreConsistency: json.doubleOrNull('score_consistency'),
      scoreHandling: json.doubleOrNull('score_handling'),
      computedAt: json.dateTimeOrNull('computed_at'),
    );
  }

  final String id;
  final String sessionId;
  final int? bestLapMs;
  final int? avgLapMs;
  final int? lapCount;

  /// Sum of racing-lap durations — **not** wall-clock session length. Compare
  /// against `endedAt - startedAt` deliberately if the wall-clock figure is
  /// what's wanted; they measure different things.
  final int? totalTimeMs;
  final double? topSpeedMph;

  /// 3-axis magnitude **including gravity** (`sqrt(x²+y²+z²)`), so it reads
  /// ~1.0 at a dead stop. Not a cornering figure — see `lap_analysis.dart` for
  /// the client-derived lateral/longitudinal peaks.
  final double? topAccelG;

  /// All four scores are 0–10, matching the product spec exactly.
  final double? scoreOverall;
  final double? scorePerformance;
  final double? scoreConsistency;
  final double? scoreHandling;
  final DateTime? computedAt;
}

/// `model.Lap`.
///
/// There is no validity flag anywhere in the API — `lapNumber == 0` is the
/// only convention, marking the out-lap, and it is excluded from every summary
/// stat server-side. Treat it the same way client-side rather than inventing
/// an `isValid` concept with nowhere to persist it.
@immutable
class ApiLap {
  const ApiLap({
    required this.id,
    required this.sessionId,
    required this.lapNumber,
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.createdAt,
  });

  factory ApiLap.fromJson(Map<String, Object?> json) {
    return ApiLap(
      id: json.string('id'),
      sessionId: json.string('session_id'),
      // Always present, including a legitimate 0 — the out-lap, not a missing
      // value, so this must not be nullable the way durationMs is.
      lapNumber: json.integer('lap_number'),
      startedAt: json.dateTimeOrNull('started_at'),
      endedAt: json.dateTimeOrNull('ended_at'),
      durationMs: json.integerOrNull('duration_ms'),
      createdAt: json.dateTimeOrNull('created_at'),
    );
  }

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
}

/// `model.TelemetrySample` — one GPS/IMU fix, roughly 10 Hz.
///
/// Every float here lacks `omitempty` on the wire — they're always sent,
/// including a legitimate `0.0` — but `doubleOrNull`-with-fallback is used
/// anyway rather than a bare cast, for the same reason as [ApiSession]'s
/// timestamps: a guarantee the client can't verify shouldn't be trusted with a
/// crash.
@immutable
class ApiTelemetrySample {
  const ApiTelemetrySample({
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
    this.obd = const <String, Object?>{},
    this.recordedAt,
  });

  factory ApiTelemetrySample.fromJson(Map<String, Object?> json) {
    return ApiTelemetrySample(
      id: json.string('id'),
      sessionId: json.string('session_id'),
      lapId: json.stringOrNull('lap_id'),
      lapNumber: json.integerOrNull('lap_number'),
      elapsedS: json.doubleValue('elapsed_s'),
      gpsUpdate: json.boolean('gps_update'),
      gpsDelaySeconds: json.doubleValue('gps_delay_s'),
      accuracyM: json.doubleValue('accuracy_m'),
      lat: json.doubleValue('lat'),
      lng: json.doubleValue('lng'),
      altitudeM: json.doubleValue('altitude_m'),
      speedMph: json.doubleValue('speed_mph'),
      heading: json.doubleValue('heading'),
      accelX: json.doubleValue('accel_x'),
      accelY: json.doubleValue('accel_y'),
      accelZ: json.doubleValue('accel_z'),
      obdUpdate: json.boolean('obd_update'),
      obd: json.objectOrNull('obd') ?? const <String, Object?>{},
      recordedAt: json.dateTimeOrNull('recorded_at'),
    );
  }

  final String id;
  final String sessionId;
  final String? lapId;
  final int? lapNumber;

  /// Seconds since session start — the sample's position on the timeline for
  /// playback and mini-sector division.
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

  /// Lateral G — cornering. The figure `top_accel_g` on the summary can't
  /// isolate; use this directly for a max-lateral-G stat.
  final double accelY;

  /// Vertical G, includes gravity.
  final double accelZ;
  final bool obdUpdate;

  /// Engine channels for this sample, empty when none were logged.
  ///
  /// A `json.RawMessage` passthrough on the server — Perseus never inspects
  /// it — so **the key names are a client-side contract**, exactly like the
  /// track geometry columns. They are written in RaceRender's display form
  /// (`Engine Speed (RPM)`) rather than a canonical slug, because that is the
  /// only consumer of them and the export would otherwise need a second
  /// name-mapping table that could silently drift out of step with the keys.
  final Map<String, Object?> obd;

  final DateTime? recordedAt;

  GeoPoint get position => GeoPoint(latitude: lat, longitude: lng);
}
