import 'package:flutter/foundation.dart';

import '../../core/units/geo_point.dart';
import '../../core/units/lap_time.dart';
import '../api/models/api_session.dart';
import '../api/models/session_scoring.dart';

/// The three things a session card has to be able to say about its analysis.
///
/// They are not a spectrum, and the middle one is the reason this enum exists
/// rather than a nullable score: a summary with no headline score is **not** a
/// summary that hasn't arrived. Perseus withholds the overall when confidence
/// falls under its floor, on an otherwise complete analysis, and a card that
/// renders that as a spinner promises a number that is never coming.
enum SessionScoring {
  /// No summary yet. Pending, processing or failed alike — all three are the
  /// server's to resolve, and it retries failures on its own.
  running,

  /// Analysed, and deliberately unscored: the inputs could not support a
  /// headline verdict. Whatever else the summary holds is still real.
  unscored,

  /// Analysed and scored.
  scored,
}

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
    this.isPersonalBest = false,
    this.visibility,
    this.summaryStatus,
    this.summaryAttempts,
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

  /// How far analysis has got. Null on a row synced by a build or a server
  /// that predates the column, which reads as *nothing known* rather than as
  /// any particular stage.
  final SummaryStatus? summaryStatus;

  /// Failed analysis attempts, only meaningful beside
  /// [SummaryStatus.maxAttempts] — see [analysisStalled].
  final int? summaryAttempts;

  /// Nullable here where it is required on a local recording: this side is a
  /// cache of a server row, and a session synced down by a build that predates
  /// the column — or from a Perseus that omitted it — has nothing to say. A
  /// screen reading this treats null as "assume laps", which is how every
  /// session behaved before the field existed.
  final SessionType? sessionType;

  /// The server's flag for the driver's best session at this layout — see
  /// `ApiSession.isPersonalBest`.
  final bool isPersonalBest;

  /// Null on a row saved before sharing existed. See [sharedVisibility].
  final SessionVisibility? visibility;

  /// Who can open this session. Where the phone wasn't told, it is what the
  /// server gave every session it already had: a free drive was made private,
  /// and the rest go with the profile.
  SessionVisibility get sharedVisibility =>
      visibility ??
      (sessionType == SessionType.freeDrive
          ? SessionVisibility.private
          : SessionVisibility.profile);

  /// Whether this session was driven with lap timing at all. Null reads as
  /// yes — see [sessionType].
  bool get timesLaps => sessionType?.timesLaps ?? true;

  /// The type is what the driver chose; the server's reasons cover rows
  /// recorded before the type existed. Either one is enough.
  bool get isFreeDrive =>
      sessionType == SessionType.freeDrive || (summary?.isFreeDrive ?? false);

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

  /// Which of the three card states this session is in — see [SessionScoring].
  ///
  /// The summary decides it, not [summaryStatus]: a session being re-scored is
  /// `processing` while still carrying the numbers from last time, and blanking
  /// a card that has something true to show would be a worse answer than a
  /// slightly stale one.
  SessionScoring get scoring => switch (summary) {
    null => SessionScoring.running,
    StoredSessionSummary(scoreOverall: final double _) => SessionScoring.scored,
    _ => SessionScoring.unscored,
  };

  /// Analysis has errored and the server has stopped retrying it.
  ///
  /// The one case where [SessionScoring.running] is a lie: a sweeper picks
  /// failures back up every few minutes, but only until the attempt cap, and
  /// past that "check back shortly" is telling a driver to wait for something
  /// nothing is working on. The summary offers to ask for another run.
  bool get analysisStalled =>
      summaryStatus == SummaryStatus.failed &&
      (summaryAttempts ?? 0) >= SummaryStatus.maxAttempts;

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
///
/// **Two things fill this in, and [isDetailed] says which.** The session list
/// embeds a card projection on every row — best lap, lap count, total time, top
/// speed, the headline score, its confidence and why it is missing — and the detail route carries
/// the whole analysis. Everything a projection cannot know reads as null here,
/// exactly like a genuinely absent field, so nothing but that flag can tell a
/// summary that has not been fetched in full from one that simply has little to
/// say.
@immutable
class StoredSessionSummary {
  const StoredSessionSummary({
    this.isDetailed = false,
    this.isOutdated = false,
    this.bestLapMs,
    this.avgLapMs,
    this.lapCount,
    this.totalTimeMs,
    this.topSpeedMph,
    this.topAccelG,
    this.totalDistanceM,
    this.durationMs,
    this.avgSpeedMph,
    this.maxLatG,
    this.maxLongG,
    this.peakG,
    this.scoreVersion,
    this.scorePace,
    this.scoreConsistency,
    this.scoreControl,
    this.scoreExecution,
    this.controlGripScore,
    this.controlSmoothScore,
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
    this.traceChannels,
    this.computedAt,
  });

  /// The whole analysis, as the detail route sends it.
  factory StoredSessionSummary.fromApi(ApiSessionSummary summary) =>
      StoredSessionSummary(
        isDetailed: true,
        bestLapMs: summary.bestLapMs,
        avgLapMs: summary.avgLapMs,
        lapCount: summary.lapCount,
        totalTimeMs: summary.totalTimeMs,
        topSpeedMph: summary.topSpeedMph,
        topAccelG: summary.topAccelG,
        totalDistanceM: summary.totalDistanceM,
        durationMs: summary.durationMs,
        avgSpeedMph: summary.avgSpeedMph,
        maxLatG: summary.maxLatG,
        maxLongG: summary.maxLongG,
        peakG: summary.peakG,
        scoreVersion: summary.scoreVersion,
        scorePace: summary.scorePace,
        scoreConsistency: summary.scoreConsistency,
        scoreControl: summary.scoreControl,
        controlGripScore: summary.controlGripScore,
        controlSmoothScore: summary.controlSmoothScore,
        scoreExecution: summary.scoreExecution,
        scoreImprovement: summary.scoreImprovement,
        scoreOverall: summary.scoreOverall,
        scoreConfidence: summary.scoreConfidence,
        scoreReasons: summary.scoreReasons,
        paceReferenceMs: summary.paceReferenceMs,
        paceReferenceSource: summary.paceReferenceSource,
        theoreticalBestMs: summary.theoreticalBestMs,
        cleanLapCount: summary.cleanLapCount,
        segmentCount: summary.segmentCount,
        segmentSource: summary.segmentSource,
        cornerCount: summary.cornerCount,
        traceChannels: summary.traceChannels,
        computedAt: summary.computedAt,
      );

  /// The few figures a list row comes with.
  factory StoredSessionSummary.fromBrief(ApiSessionSummaryBrief brief) =>
      StoredSessionSummary(
        bestLapMs: brief.bestLapMs,
        lapCount: brief.lapCount,
        totalTimeMs: brief.totalTimeMs,
        topSpeedMph: brief.topSpeedMph,
        scoreOverall: brief.scoreOverall,
        scoreConfidence: brief.scoreConfidence,
        scoreReasons: const ScoreReasons.empty().withOverall(
          overall: brief.scoreOverall,
          reason: brief.scoreOverallReason,
        ),
        computedAt: brief.computedAt,
      );

  /// Whether the whole analysis is here, or only the list's card projection.
  ///
  /// What the summary screen asks before deciding to fetch: a projection is a
  /// cache hit for a row and a cache *miss* for a scorecard, and treating it as
  /// the latter would silently drop every sub-score, reason and theoretical
  /// best from the screen that exists to show them.
  final bool isDetailed;

  /// The full analysis is here, but the server has computed a newer one. Still
  /// worth showing while that is fetched, and all there is without a signal.
  final bool isOutdated;

  final int? bestLapMs;
  final int? avgLapMs;
  final int? lapCount;
  final int? totalTimeMs;
  final double? topSpeedMph;
  final double? topAccelG;

  /// Ground covered. The headline a free drive has instead of a lap time.
  final double? totalDistanceM;

  /// First-to-last sample time, and distance over moving time. Null on
  /// summaries computed before the server sent them.
  final int? durationMs;
  final double? avgSpeedMph;

  /// Peak load in the car's axes — see `ApiSessionSummary.maxLatG`.
  final double? maxLatG;
  final double? maxLongG;

  /// 95th-percentile load — see `ApiSessionSummary.peakG`.
  final double? peakG;

  /// 1 legacy · 2 v1.5 · 3 v2. Older rows keep their generation — they were
  /// never backfilled — so this is how a screen tells a v2 null-with-a-reason
  /// from a v1 fabricated 5.0.
  final int? scoreVersion;

  final double? scorePace;
  final double? scoreConsistency;
  final double? scoreControl;
  final double? scoreExecution;

  /// The halves of [scoreControl] as Perseus computed them. See
  /// [ApiSessionSummary.controlGripScore].
  final double? controlGripScore;
  final double? controlSmoothScore;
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

  /// Trace channel ids the server can graph this session by, or null when the
  /// summary predates the field.
  final List<String>? traceChannels;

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
    SessionScore.execution => scoreExecution,
    SessionScore.improvement => scoreImprovement,
    SessionScore.overall => scoreOverall,
  };

  /// A session with no laps at all — a free drive, which gets its own card
  /// rather than a scorecard with three empty slots.
  bool get isFreeDrive => scoreReasons.isFreeDrive;

  /// Below this [scoreConfidence] a score is shown dimmed and labelled. With a
  /// good recording, four clean laps fall under it and five clear it.
  static const double _confidentFrom = 0.7;

  /// Whether the scores rest on too little to be taken at face value. One
  /// answer for the whole session: every score is built from the same laps. An
  /// absent confidence is an older summary, not a doubtful one.
  bool get isLowConfidence =>
      scoreConfidence != null && scoreConfidence! < _confidentFrom;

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
    this.invalidReason,
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.createdAt,
  });

  factory StoredLap.fromApi(ApiLap lap) => StoredLap(
    id: lap.id,
    sessionId: lap.sessionId,
    lapNumber: lap.lapNumber,
    quality: lap.quality,
    qualityReason: lap.qualityReason,
    invalidReason: lap.invalidReason,
    startedAt: lap.startedAt?.toUtc(),
    endedAt: lap.endedAt?.toUtc(),
    durationMs: lap.durationMs,
    createdAt: lap.createdAt?.toUtc(),
  );

  final String id;
  final String sessionId;
  final int lapNumber;

  /// What the classifier made of this lap. Defaults to
  /// [LapQuality.unclassified] — never to clean — so a lap synced before the
  /// column existed reads as *not yet judged*, which is what it is.
  final LapQuality quality;

  /// The server's English sentence behind [quality]. Never shown.
  final String? qualityReason;

  /// The rule behind an invalid [quality], when the server says.
  final LapInvalidReason? invalidReason;

  final DateTime? startedAt;

  /// Null until the lap closes.
  final DateTime? endedAt;
  final int? durationMs;
  final DateTime? createdAt;

  /// The `lapNumber == 0` convention, kept for sessions that predate
  /// [quality]. Anything comparative should ask [quality] instead: an out-lap
  /// is only one of six ways a lap fails to be clean.
  bool get isOutLap => lapNumber == 0;

  /// Out and in laps, which no one races against.
  bool get isEdge =>
      isOutLap || quality == LapQuality.out || quality == LapQuality.in_;

  /// Whether the lap has a time. Zero is not one: a recording that stops just
  /// past the line leaves a last lap of a single fix, stored as 0 ms.
  bool get isClosed => (durationMs ?? 0) > 0;

  /// A timed lap that isn't an out or in lap: the only kind a driver is shown.
  bool get isRaced => isClosed && !isEdge;

  LapTime? get duration =>
      isClosed ? LapTime.fromMilliseconds(durationMs!) : null;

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
    this.lapNumber,
    this.gpsUpdate = false,
    this.accuracyM = 0,
    this.altitudeM = 0,
    this.speedMph = 0,
    this.heading = 0,
    this.accelX = 0,
    this.accelY = 0,
    this.accelZ = 0,
    this.obd,
  });

  /// Reads a session's telemetry from the server's column form, one array per
  /// field. Ids are made here: the column form has none, and a sample only
  /// needs telling apart from its neighbours.
  static List<StoredSample> fromColumns(
    String sessionId,
    Map<String, Object?> json,
  ) {
    List<Object?> column(String key) => switch (json[key]) {
      final List<Object?> values => values,
      _ => const <Object?>[],
    };
    double number(List<Object?> values, int i) =>
        i < values.length && values[i] is num
        ? (values[i]! as num).toDouble()
        : 0;

    final List<Object?> elapsedS = column('elapsed_s');
    final List<Object?> lapNumber = column('lap_number');
    final List<Object?> gpsUpdate = column('gps_update');
    final List<Object?> accuracyM = column('accuracy_m');
    final List<Object?> lat = column('lat');
    final List<Object?> lng = column('lng');
    final List<Object?> altitudeM = column('altitude_m');
    final List<Object?> speedMph = column('speed_mph');
    final List<Object?> heading = column('heading');
    final List<Object?> accelX = column('accel_x');
    final List<Object?> accelY = column('accel_y');
    final List<Object?> accelZ = column('accel_z');
    final Map<String, Object?> obd = switch (json['obd']) {
      final Map<String, Object?> channels => channels,
      _ => const <String, Object?>{},
    };

    Map<String, double>? readingsAt(int i) {
      final Map<String, double> readings = <String, double>{
        for (final MapEntry<String, Object?> channel in obd.entries)
          if (channel.value case final List<Object?> values
              when i < values.length)
            if (values[i] case final num value) channel.key: value.toDouble(),
      };
      return readings.isEmpty ? null : readings;
    }

    return <StoredSample>[
      for (int i = 0; i < elapsedS.length; i++)
        StoredSample(
          id: '$sessionId/$i',
          sessionId: sessionId,
          lapNumber: i < lapNumber.length
              ? (lapNumber[i] as num?)?.toInt()
              : null,
          elapsedS: number(elapsedS, i),
          gpsUpdate: i < gpsUpdate.length && gpsUpdate[i] == true,
          accuracyM: number(accuracyM, i),
          lat: number(lat, i),
          lng: number(lng, i),
          altitudeM: number(altitudeM, i),
          speedMph: number(speedMph, i),
          heading: number(heading, i),
          accelX: number(accelX, i),
          accelY: number(accelY, i),
          accelZ: number(accelZ, i),
          obd: readingsAt(i),
        ),
    ];
  }

  final String id;
  final String sessionId;
  final int? lapNumber;
  final double elapsedS;
  final bool gpsUpdate;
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

  /// Engine channels for this sample, or null when it carried no fresh
  /// reading. Sparse by design — see `fillObdForward` for the carry-forward
  /// playback needs.
  final Map<String, double>? obd;

  GeoPoint get position => GeoPoint(latitude: lat, longitude: lng);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is StoredSample && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
