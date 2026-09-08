import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import 'json.dart';
import 'session_scoring.dart';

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

/// `model.SummaryStatus` — how far a session's asynchronous analysis has got.
///
/// It exists because an absent summary is ambiguous on its own: a session
/// closed ten seconds ago and one whose analysis has errored three times both
/// arrive carrying nothing, and only this tells them apart.
///
/// **None of the three unfinished states is a prompt for the driver.** Perseus
/// re-dispatches failed analysis from a background sweeper, there is no retry
/// endpoint to call, and every failure path in the pipeline is a database call
/// rather than a verdict on the drive — a `failed` session is infrastructure
/// having a bad minute, not data that cannot be scored. So [pending],
/// [processing] and [failed] all read as *still working on it* on screen, and
/// nothing anywhere offers a button to hurry them along.
enum SummaryStatus {
  /// Nothing dispatched yet, or a dead compute reclaimed. Also the resting
  /// state of every live session, which has nothing to summarise.
  pending('pending'),

  /// A compute is running — or died holding the lock, which the server times
  /// out back to [pending] rather than believing forever.
  processing('processing'),

  /// A summary exists and is current. Note the converse does not hold: a
  /// session being re-scored is [processing] while still carrying its previous
  /// summary, which is worth showing.
  ready('ready'),

  /// The compute errored. Rare by design, and transient in almost every case.
  failed('failed');

  const SummaryStatus(this.apiValue);

  final String apiValue;

  /// How many times Perseus re-dispatches a failing analysis before leaving it
  /// alone — `model.MaxSummaryAttempts`.
  ///
  /// Copied rather than read off the wire because the list response carries the
  /// attempt count without the cap; only the detail route's `202` sends both.
  /// The cost of this drifting is that one empty state softens its wording an
  /// attempt early or late, which is why a copy is tolerable here and would not
  /// be if a request depended on it.
  static const int maxAttempts = 3;

  /// Unrecognised values map to null rather than throwing — same reasoning as
  /// [SessionStatus.fromApi].
  static SummaryStatus? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final SummaryStatus status in SummaryStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }
}

/// `model.SessionSummaryBrief` — the part of a summary a session card renders,
/// embedded on every element of `GET /api/v1/sessions`.
///
/// Deliberately not the whole [ApiSessionSummary]. Sector times, score reasons,
/// the segment matrix and the pace reference are none of a list's business and
/// would be paid for on every page; they stay on the detail route. This
/// projection is what turned a page of twenty sessions from twenty-one
/// authenticated round trips into one.
///
/// **A null [scoreOverall] here does not mean "still computing".** Perseus
/// withholds the headline whenever [scoreConfidence] falls under its floor, on
/// a summary that is otherwise complete. The confidence travels alongside it
/// for exactly that reason: the pair is what lets a card say *not scored*
/// instead of *scoring*, and `ApiSession.summaryStatus` is what says which.
@immutable
class ApiSessionSummaryBrief {
  const ApiSessionSummaryBrief({
    this.bestLapMs,
    this.lapCount,
    this.totalTimeMs,
    this.topSpeedMph,
    this.scoreOverall,
    this.scoreConfidence,
  });

  factory ApiSessionSummaryBrief.fromJson(Map<String, Object?> json) {
    return ApiSessionSummaryBrief(
      bestLapMs: json.integerOrNull('best_lap_ms'),
      lapCount: json.integerOrNull('lap_count'),
      totalTimeMs: json.integerOrNull('total_time_ms'),
      topSpeedMph: json.doubleOrNull('top_speed_mph'),
      scoreOverall: json.doubleOrNull('score_overall'),
      scoreConfidence: json.doubleOrNull('score_confidence'),
    );
  }

  final int? bestLapMs;
  final int? lapCount;
  final int? totalTimeMs;
  final double? topSpeedMph;
  final double? scoreOverall;
  final double? scoreConfidence;
}

/// `model.Session`.
///
/// There is no track name here, and no sub-scores — those live on
/// [ApiSessionSummary], one call away. What *is* here since the list grew a
/// card projection is [summary]: enough to draw a row without asking again.
/// [trackConfigId] is nullable: the session manager only tags a session with a
/// config when GPS lands inside a known track's bounds, and the column is
/// `ON DELETE SET NULL`, so a config deleted later orphans the session rather
/// than the row disappearing.
@immutable
class ApiSession {
  const ApiSession({
    required this.id,
    required this.userId,
    this.trackConfigId,
    this.status,
    this.sessionType,
    this.summaryStatus,
    this.summaryAttempts,
    this.summary,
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
      summaryStatus: SummaryStatus.fromApi(json.stringOrNull('summary_status')),
      summaryAttempts: json.integerOrNull('summary_attempts'),
      summary: switch (json.objectOrNull('summary')) {
        final Map<String, Object?> brief => ApiSessionSummaryBrief.fromJson(
          brief,
        ),
        null => null,
      },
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

  /// Where analysis has got to. Null only from a Perseus older than the
  /// column — which reads as *nothing known*, the same way a missing
  /// [sessionType] does, rather than as any particular stage.
  final SummaryStatus? summaryStatus;

  /// Failed analysis attempts, counted server-side. Read with
  /// [SummaryStatus.maxAttempts] to tell a failure still being retried from one
  /// the sweeper has given up on.
  final int? summaryAttempts;

  /// The card projection, present whenever analysis has ever produced a result.
  ///
  /// Absent while [summaryStatus] is `pending` or `failed`, and **present
  /// during a re-score**, which is `processing` and still carries the previous
  /// numbers. Showing those beats blanking the card; the status is what says
  /// whether they are current.
  final ApiSessionSummaryBrief? summary;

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
/// Every field here is nullable in the wire model, and **none of them is
/// defaulted to a number at this boundary.** That is the entire contract of
/// scoring v2: the v1 scorer answered "I don't know" with a confident-looking
/// `5.0`, and a client that reads a null back into a `0` or a `5.0` one layer
/// down reintroduces exactly that bug where nobody will look for it. A missing
/// score is null here, is null in [StoredSessionSummary], and is rendered as
/// its [scoreReasons] entry on screen.
///
/// `score_performance` is **gone** from the response and is deliberately not
/// modelled: it returned a literal null on every session from the day the v1
/// calculation (`average_speed / 85.0`, a proxy for track length rather than
/// driving) was deleted, so there was nothing to migrate off. [scorePace] is
/// its honest replacement. `score_handling` is still on the wire, deprecated
/// for one release, and also not modelled — [scoreControl] supersedes it and
/// nothing should reference the old name after this.
///
/// `sector_times_ms` is likewise not modelled: it exists in the schema and is
/// selected by the repository, but nothing in Perseus ever writes it, so it is
/// always null and its shape is undefined. Sector times are derived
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
    this.consistencySpreadMs,
    this.consistencyRmad,
    this.controlGripScore,
    this.controlSmoothScore,
    this.controlRoundness,
    this.controlPeakG,
    this.improvementSlopeMsPerLap,
    this.improvementInterceptMs,
    this.improvementGainPct,
    this.gpsAccuracyP75M,
    this.sampleRateHz,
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
      totalDistanceM: json.doubleOrNull('total_distance_m'),
      scoreVersion: json.integerOrNull('score_version'),
      scorePace: json.doubleOrNull('score_pace'),
      scoreConsistency: json.doubleOrNull('score_consistency'),
      scoreControl: json.doubleOrNull('score_control'),
      scoreImprovement: json.doubleOrNull('score_improvement'),
      scoreOverall: json.doubleOrNull('score_overall'),
      scoreConfidence: json.doubleOrNull('score_confidence'),
      scoreReasons: ScoreReasons.fromJson(json['score_reasons']),
      paceReferenceMs: json.integerOrNull('pace_reference_ms'),
      paceReferenceSource: PaceReferenceSource.fromApi(
        json.stringOrNull('pace_reference_source'),
      ),
      theoreticalBestMs: json.integerOrNull('theoretical_best_ms'),
      cleanLapCount: json.integerOrNull('clean_lap_count'),
      segmentCount: json.integerOrNull('segment_count'),
      segmentSource: SegmentSource.fromApi(json.stringOrNull('segment_source')),
      cornerCount: json.integerOrNull('corner_count'),
      consistencySpreadMs: json.integerOrNull('consistency_spread_ms'),
      consistencyRmad: json.doubleOrNull('consistency_rmad'),
      controlGripScore: json.doubleOrNull('control_grip_score'),
      controlSmoothScore: json.doubleOrNull('control_smooth_score'),
      controlRoundness: json.doubleOrNull('control_roundness'),
      controlPeakG: json.doubleOrNull('control_peak_g'),
      improvementSlopeMsPerLap: json.doubleOrNull(
        'improvement_slope_ms_per_lap',
      ),
      improvementInterceptMs: json.doubleOrNull('improvement_intercept_ms'),
      improvementGainPct: json.doubleOrNull('improvement_gain_pct'),
      gpsAccuracyP75M: json.doubleOrNull('gps_accuracy_p75_m'),
      sampleRateHz: json.doubleOrNull('sample_rate_hz'),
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

  /// Ground covered, summed over consecutive GPS fixes. The headline number
  /// for a free drive, which has no lap times to report.
  final double? totalDistanceM;

  /// Which generation of scorer produced these numbers: 1 legacy, 2 v1.5,
  /// 3 v2 (current). **Existing rows were not backfilled**, so an older
  /// session keeps its old version and its old values, and this is how a
  /// screen tells a v2 null-with-a-reason from a v1 fabricated 5.0.
  final int? scoreVersion;

  /// The four weighted sub-scores and the headline they feed, 0–10.
  ///
  /// Null means *not computable*, never *zero*, and [scoreReasons] says which
  /// of seven reasons applies. [scoreOverall] null while sub-scores are
  /// present is a confidence floor, not an error — render the sub-scores and
  /// explain the gap.
  ///
  /// **Never recompute [scoreOverall] client-side.** A null sub-score's weight
  /// (Pace 0.35 · Consistency 0.30 · Control 0.20 · Improvement 0.15) is
  /// already redistributed across the survivors server-side, so the figure
  /// that arrives is correct and a local weighted average would not be.
  final double? scorePace;
  final double? scoreConsistency;
  final double? scoreControl;
  final double? scoreImprovement;
  final double? scoreOverall;

  /// 0–1: the geometric mean of clean-lap count, GPS accuracy and sample
  /// rate. Any one bad input drags it down, which is the point — a 9.4 built
  /// on two laps of 3 Hz GPS should not look like a 9.4 built on twelve laps
  /// of 10 Hz.
  final double? scoreConfidence;

  final ScoreReasons scoreReasons;

  /// The lap time Pace was measured against, and which rung of the ladder
  /// produced it. Carried so the app can caption Pace — "2.1s off your Laguna
  /// PB in the Miata" — instead of showing a bare number out of ten.
  final int? paceReferenceMs;
  final PaceReferenceSource? paceReferenceSource;

  /// The sum of the driver's best time in each segment: the lap they
  /// demonstrably had in them. Null when the configuration carries no segment
  /// geometry, or when no segment was timed on a clean lap — which is the
  /// common case today, not a failure.
  final int? theoreticalBestMs;
  final int? cleanLapCount;

  /// How many segments the lap was divided into, and where the division came
  /// from. Both null when the configuration had no geometry to segment on.
  final int? segmentCount;
  final SegmentSource? segmentSource;

  final int? cornerCount;

  /// **The eleven components a drilldown draws its chart from.**
  ///
  /// Every one of them is null on a session analysed before the components
  /// shipped: the sweeper only picks up sessions with *no* summary, so an
  /// existing row keeps the scores it has and gains none of these. That is the
  /// expected state of a driver's whole history on the day the drilldowns
  /// launch, and it is not a gap to paper over — a screen missing its
  /// component renders the empty state rather than approximating the figure
  /// from something else it happens to have.
  ///
  /// The spread of the clean lap times: [consistencySpreadMs] in milliseconds,
  /// [consistencyRmad] as a fraction of the median.
  ///
  /// **Only the first of those is ever shown to a driver.** "Your laps land
  /// within ±0.42s" is a sentence; "0.0046" is the dimensionless input to the
  /// score curve and is useful only for comparing two sessions at different
  /// tracks.
  final int? consistencySpreadMs;
  final double? consistencyRmad;

  /// The two halves of Control, 0–10 and **pre-weight** — the 60/40 blend that
  /// produces [scoreControl] is applied after these.
  ///
  /// Shown as two bars rather than one number because they fail for opposite
  /// reasons: a 5.8 is a driver who fills the friction circle but stabs at it,
  /// *or* one who is silky and never leans on the car, and the blend cannot
  /// tell those apart. Low [controlGripScore] is lap time left on the table;
  /// low [controlSmoothScore] mostly costs tyres, which is the less urgent
  /// half.
  final double? controlGripScore;
  final double? controlSmoothScore;

  /// The friction circle's fill, 0–1, and the p95 acceleration magnitude it
  /// was measured at. Mirrored here from the g-g endpoint so the summary can
  /// show them without a second request; [controlGripScore] is exactly ten
  /// times [controlRoundness].
  final double? controlRoundness;
  final double? controlPeakG;

  /// The fitted trend through the clean lap times:
  /// `y = improvementInterceptMs + improvementSlopeMsPerLap · lapNumber`.
  ///
  /// **Shipped so the client never fits its own.** A client-side regression is
  /// a second implementation, free to disagree with the score printed above
  /// the line it draws. Negative slope means getting faster, and it is
  /// rendered with a direction word rather than as a bare signed number —
  /// nobody thinks in milliseconds per lap.
  ///
  /// [improvementInterceptMs] is the lap time at lap zero. It exists only so
  /// the segment can be drawn and is never shown.
  final double? improvementSlopeMsPerLap;
  final double? improvementInterceptMs;

  /// Total gain across the session as a percentage of a typical lap. Positive
  /// means faster — the opposite sign convention from
  /// [improvementSlopeMsPerLap], which is why the two are never formatted by
  /// the same helper.
  final double? improvementGainPct;

  /// Two of the three inputs behind [scoreConfidence]; the third is
  /// [cleanLapCount]. Raw rather than normalised, because "GPS ±14 m" tells a
  /// driver to remount their phone and "0.31" tells them nothing.
  ///
  /// [gpsAccuracyP75M] is the 75th percentile, so a few bad fixes under a
  /// bridge don't condemn a well-located session. [sampleRateHz] is the
  /// effective rate — samples over elapsed time — not the rate the device
  /// claims: a phone promising 20 Hz and dropping half its samples is a 10 Hz
  /// phone here.
  final double? gpsAccuracyP75M;
  final double? sampleRateHz;

  final DateTime? computedAt;

  /// Reads one of the four sub-scores (or the overall) by name, so a widget
  /// can render the set in a loop instead of a switch per score.
  double? score(SessionScore score) => switch (score) {
    SessionScore.pace => scorePace,
    SessionScore.consistency => scoreConsistency,
    SessionScore.control => scoreControl,
    SessionScore.improvement => scoreImprovement,
    SessionScore.overall => scoreOverall,
  };

  /// Whether this session recorded no laps at all — a free drive. See
  /// [ScoreReasons.isFreeDrive].
  bool get isFreeDrive => scoreReasons.isFreeDrive;

  /// How much of the lap the driver actually strung together: theoretical best
  /// over actual best, 0–1. A one-line derivation the backend deliberately
  /// leaves to the client, and the figure that separates "can't go quicker"
  /// from "can't put it together". Null unless both halves exist.
  double? get execution {
    final int? theoretical = theoreticalBestMs;
    final int? best = bestLapMs;
    if (theoretical == null || best == null || best <= 0) return null;
    return theoretical / best;
  }

  /// The time between the lap driven and the lap the segments say was
  /// available. Null unless both exist; never negative in practice, since the
  /// theoretical best is a sum of bests.
  int? get timeLeftOnTableMs {
    final int? theoretical = theoreticalBestMs;
    final int? best = bestLapMs;
    if (theoretical == null || best == null) return null;
    return best - theoretical;
  }
}

/// `model.Lap`.
///
/// [quality] is the classifier's verdict on how representative the lap is, and
/// it — not the old `lapNumber == 0` convention — is what every comparison
/// server-side is computed on. The convention survives as [isOutLap] because a
/// session recorded before the column existed still has to render, but nothing
/// comparative should use it: an out-lap is only one of seven ways a lap can
/// fail to be clean.
@immutable
class ApiLap {
  const ApiLap({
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

  factory ApiLap.fromJson(Map<String, Object?> json) {
    return ApiLap(
      id: json.string('id'),
      sessionId: json.string('session_id'),
      // Always present, including a legitimate 0 — the out-lap, not a missing
      // value, so this must not be nullable the way durationMs is.
      lapNumber: json.integer('lap_number'),
      quality: LapQuality.fromApi(json.stringOrNull('quality')),
      qualityReason: json.stringOrNull('quality_reason'),
      startedAt: json.dateTimeOrNull('started_at'),
      endedAt: json.dateTimeOrNull('ended_at'),
      durationMs: json.integerOrNull('duration_ms'),
      createdAt: json.dateTimeOrNull('created_at'),
    );
  }

  final String id;
  final String sessionId;
  final int lapNumber;

  /// Defaults to [LapQuality.unclassified], never to clean — see
  /// [LapQuality.fromApi]. An older Perseus omits the field entirely and its
  /// laps genuinely have not been judged.
  final LapQuality quality;

  /// A short server-authored sentence explaining how the classifier reached
  /// [quality]. **Not localized** — it comes from Perseus in English, so it is
  /// shown on demand as supporting detail beneath localized copy, never as the
  /// only thing a driver is given to read.
  final String? qualityReason;

  final DateTime? startedAt;

  /// Null until the lap closes.
  final DateTime? endedAt;
  final int? durationMs;
  final DateTime? createdAt;

  /// The `lapNumber == 0` convention, kept for sessions that predate
  /// [quality]. Prefer `quality.isClean` for anything comparative.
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
