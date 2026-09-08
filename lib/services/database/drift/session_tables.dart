import 'package:drift/drift.dart';

import 'track_tables.dart';

/// The synced session catalog.
///
/// A cache of a server-owned table, same as [TrackRows] — every session here
/// is re-fetchable from `GET /api/v1/sessions`, so it can be dropped and
/// rebuilt by `onUpgrade` exactly like the tracks tables. That stops being
/// true the day anything on-device is authored locally (a draft note, an
/// offline-recorded session) rather than only ever synced down.
@DataClassName('SessionRow')
class SessionRows extends Table {
  TextColumn get id => text()();

  TextColumn get userId => text()();

  /// Nullable on the wire and here: the session manager only tags a session
  /// with a config when GPS lands inside a known track's bounds, and the
  /// column is `ON DELETE SET NULL` upstream.
  TextColumn get trackConfigId => text().nullable()();

  /// `staging` / `active` / `closed` / `historical`, stored denormalised so an
  /// unrecognised future value round-trips through an older build untouched —
  /// same reasoning as [TrackRows.trackType].
  TextColumn get status => text().nullable()();

  /// `circuit` / `hill_climb` / `free_drive` / `drag`, denormalised for the
  /// same reason as [status]. Nullable because this is a cache: a row synced
  /// before Perseus grew the column has none, and the next full sync fills it.
  TextColumn get sessionType => text().nullable()();

  /// `pending` / `processing` / `ready` / `failed`, denormalised for the same
  /// reason as [status]. This is what separates a session whose analysis is on
  /// its way from one that has none and never will — an absent summary alone
  /// cannot say which.
  TextColumn get summaryStatus => text().nullable()();

  /// Failed analysis attempts. Only ever read against
  /// `SummaryStatus.maxAttempts`, to tell a failure the server is still
  /// retrying from one it has given up on.
  IntColumn get summaryAttempts => integer().nullable()();

  DateTimeColumn get startedAt => dateTime().nullable()();

  /// Null while the session is still open.
  DateTimeColumn get endedAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime().nullable()();

  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// One row per session — a session has exactly one current summary, so this
/// is keyed by [sessionId] rather than the summary's own server-side id, which
/// makes `insertOnConflictUpdate` naturally replace-in-place on every sync.
///
/// **A row here is filled from either of two sources, and [detailed] says
/// which.** The session list embeds a card projection — best lap, lap count,
/// total time, top speed and the headline score — which is enough to draw a
/// row and is written for every session on every sync. The detail route
/// carries the whole analysis. The projection's columns are a strict subset,
/// so the two share a row: a brief write fills its six columns and leaves the
/// rest of a detailed row exactly as it found them.
@DataClassName('SessionSummaryRow')
class SessionSummaryRows extends Table {
  /// The summary row's own id, kept for parity with the wire model. Not the
  /// primary key here, and **nullable because the card projection has none** —
  /// a session whose summary has only ever arrived embedded in the list has
  /// nothing to put here, and inventing an id would be a lie the detail fetch
  /// would then have to overwrite.
  TextColumn get id => text().nullable()();

  TextColumn get sessionId => text().references(SessionRows, #id)();

  /// Whether this row holds the full analysis or only the card projection.
  ///
  /// Load-bearing rather than bookkeeping: the summary screen decides whether
  /// to fetch `/summary` by asking this. Without it, the projection written by
  /// every sync would look like a cache hit and the screen would render a
  /// scorecard with its sub-scores, reasons and theoretical best missing, with
  /// nothing left anywhere to notice the gap.
  BoolColumn get detailed => boolean().withDefault(const Constant(false))();

  IntColumn get bestLapMs => integer().nullable()();

  IntColumn get avgLapMs => integer().nullable()();

  IntColumn get lapCount => integer().nullable()();

  /// Sum of racing-lap durations, not wall-clock session length.
  IntColumn get totalTimeMs => integer().nullable()();

  RealColumn get topSpeedMph => real().nullable()();

  /// 3-axis magnitude including gravity — see `ApiSessionSummary.topAccelG`.
  RealColumn get topAccelG => real().nullable()();

  /// Ground covered, the headline number for a free drive.
  RealColumn get totalDistanceM => real().nullable()();

  /// Which generation of scorer produced these values — 1 legacy, 2 v1.5,
  /// 3 v2. Existing server rows were never backfilled, so a synced session
  /// keeps whatever version scored it.
  IntColumn get scoreVersion => integer().nullable()();

  /// The four sub-scores and their headline, 0–10 and **genuinely nullable**.
  /// A null here is "not computable", never zero: the reason lives in
  /// [scoreReasons], and defaulting one of these to a number at any layer
  /// reintroduces the fabricated-5.0 bug scoring v2 exists to remove.
  ///
  /// `scorePerformance` and `scoreHandling` are gone. The first never carried
  /// a value; the second is superseded by [scoreControl] and is not cached
  /// even while the wire still sends it, so nothing downstream can read the
  /// deprecated name by habit.
  RealColumn get scorePace => real().nullable()();

  RealColumn get scoreConsistency => real().nullable()();

  RealColumn get scoreControl => real().nullable()();

  RealColumn get scoreImprovement => real().nullable()();

  RealColumn get scoreOverall => real().nullable()();

  /// 0–1. Shown beside the scores, because a 9.4 from two laps of 3 Hz GPS is
  /// not the same claim as a 9.4 from twelve laps of 10 Hz.
  RealColumn get scoreConfidence => real().nullable()();

  /// `score_reasons` as its JSON object, verbatim.
  ///
  /// Text rather than a column per score for the same reason the OBD blob is
  /// text: the reason vocabulary is the server's to extend, and a column per
  /// value would mean a migration every time Perseus names a new one — while a
  /// reason this build doesn't recognise still round-trips and still reads as
  /// *an explanation exists*.
  TextColumn get scoreReasons => text().nullable()();

  /// What Pace was measured against, and which rung of the ladder produced it.
  IntColumn get paceReferenceMs => integer().nullable()();

  TextColumn get paceReferenceSource => text().nullable()();

  /// The lap the segments say was available, and how many clean laps backed
  /// it. Null at a configuration with no segment geometry — the common case.
  IntColumn get theoreticalBestMs => integer().nullable()();

  IntColumn get cleanLapCount => integer().nullable()();

  IntColumn get segmentCount => integer().nullable()();

  /// `split_lines` or `corners`, denormalised so an unrecognised future source
  /// round-trips through an older build — same reasoning as [SessionRows.status].
  TextColumn get segmentSource => text().nullable()();

  IntColumn get cornerCount => integer().nullable()();

  /// The eleven score components a drilldown draws its chart from — see
  /// `ApiSessionSummary.consistencySpreadMs` and the fields beside it.
  ///
  /// Cached rather than re-fetched because they arrive on the summary a
  /// drilldown has already loaded, and null here means the same thing it means
  /// on the wire: this session was analysed before the components existed. No
  /// column below is defaulted to a number, for the same reason none of the
  /// scores is.
  IntColumn get consistencySpreadMs => integer().nullable()();

  RealColumn get consistencyRmad => real().nullable()();

  RealColumn get controlGripScore => real().nullable()();

  RealColumn get controlSmoothScore => real().nullable()();

  RealColumn get controlRoundness => real().nullable()();

  RealColumn get controlPeakG => real().nullable()();

  /// The fitted trend line, as the server fitted it. Stored so the chart is
  /// drawn from the same two numbers the score was computed from and cannot
  /// disagree with it.
  RealColumn get improvementSlopeMsPerLap => real().nullable()();

  RealColumn get improvementInterceptMs => real().nullable()();

  RealColumn get improvementGainPct => real().nullable()();

  RealColumn get gpsAccuracyP75M => real().nullable()();

  RealColumn get sampleRateHz => real().nullable()();

  DateTimeColumn get computedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{sessionId};
}

/// Laps, one row per lap including the `lapNumber == 0` out-lap.
@DataClassName('LapRow')
class LapRows extends Table {
  TextColumn get id => text()();

  TextColumn get sessionId => text().references(SessionRows, #id)();

  IntColumn get lapNumber => integer()();

  /// The classifier's verdict — `clean` / `out` / `in` / `traffic` /
  /// `incident` / `invalid` / `unclassified` — denormalised like every other
  /// server-owned enum here. Nullable because this is a cache: a row synced
  /// before Perseus grew the column has none, and it reads back as
  /// `unclassified`, never as clean.
  TextColumn get quality => text().nullable()();

  /// The server's own sentence explaining that verdict. English, unlocalized,
  /// and shown as supporting detail rather than as primary copy.
  TextColumn get qualityReason => text().nullable()();

  DateTimeColumn get startedAt => dateTime().nullable()();

  /// Null until the lap closes.
  DateTimeColumn get endedAt => dateTime().nullable()();

  IntColumn get durationMs => integer().nullable()();

  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Telemetry samples, roughly 10 Hz. Fetched and stored per lap — never a
/// whole session eagerly — so the index matters: every read is scoped to one
/// `(sessionId, lapNumber)` pair.
@TableIndex(
  name: 'sample_session_lap_idx',
  columns: <Symbol>{#sessionId, #lapNumber},
)
@DataClassName('SampleRow')
class SampleRows extends Table {
  TextColumn get id => text()();

  TextColumn get sessionId => text().references(SessionRows, #id)();

  TextColumn get lapId => text().nullable()();

  IntColumn get lapNumber => integer().nullable()();

  /// Seconds since session start — the sample's position on the playback
  /// timeline and the input to mini-sector division.
  RealColumn get elapsedS => real()();

  BoolColumn get gpsUpdate => boolean().withDefault(const Constant(false))();

  RealColumn get gpsDelaySeconds => real().withDefault(const Constant(0))();

  RealColumn get accuracyM => real().withDefault(const Constant(0))();

  RealColumn get lat => real()();

  RealColumn get lng => real()();

  RealColumn get altitudeM => real().withDefault(const Constant(0))();

  RealColumn get speedMph => real().withDefault(const Constant(0))();

  RealColumn get heading => real().withDefault(const Constant(0))();

  /// Longitudinal G — braking and acceleration.
  RealColumn get accelX => real().withDefault(const Constant(0))();

  /// Lateral G — cornering, the input to the racing-line colouring and the
  /// max-lateral-G stat neither exists on the summary.
  RealColumn get accelY => real().withDefault(const Constant(0))();

  /// Vertical G, includes gravity.
  RealColumn get accelZ => real().withDefault(const Constant(0))();

  BoolColumn get obdUpdate => boolean().withDefault(const Constant(false))();

  /// Engine channels as a JSON object, null on every sample that did not carry
  /// a fresh reading — which is most of them, since an adapter answers far
  /// more slowly than fixes arrive. Playback fills the gaps forward.
  ///
  /// Text rather than columns for the same reason as on the recording side:
  /// the channel list is the driver's to choose, so a column per PID would
  /// mean a migration every time someone added one.
  TextColumn get obd => text().nullable()();

  DateTimeColumn get recordedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
