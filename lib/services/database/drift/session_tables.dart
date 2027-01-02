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

  /// The server's flag for the best session at its layout — see
  /// `ApiSession.isPersonalBest`.
  BoolColumn get isPersonalBest =>
      boolean().withDefault(const Constant(false))();

  /// `profile` / `private`. Null on a row saved before sharing existed: see
  /// `StoredSession.sharedVisibility`.
  TextColumn get visibility => text().nullable()();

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

  /// Elapsed first-to-last sample time, and distance over moving time. Only
  /// the detail route fills these.
  IntColumn get durationMs => integer().nullable()();

  RealColumn get avgSpeedMph => real().nullable()();

  /// Peak load in the car's axes — see `ApiSessionSummary.maxLatG`.
  RealColumn get maxLatG => real().nullable()();

  RealColumn get maxLongG => real().nullable()();

  /// 95th-percentile load — see `ApiSessionSummary.peakG`.
  RealColumn get peakG => real().nullable()();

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

  RealColumn get scoreExecution => real().nullable()();

  /// The two halves of [scoreControl], as the scorer sent them.
  RealColumn get controlGripScore => real().nullable()();

  RealColumn get controlSmoothScore => real().nullable()();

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

  /// `trace_channels` as a JSON array, NULL when the server never sent it.
  TextColumn get traceChannels => text().nullable()();

  DateTimeColumn get computedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{sessionId};
}

/// What the server answered about a session, kept as it came.
///
/// One row per question: a session's laps, its telemetry, its grip plot. The
/// screens parse the same JSON whether it arrived a moment ago or last season,
/// so a new kind of analysis needs no table and no migration.
@DataClassName('SavedResponseRow')
class SavedResponseRows extends Table {
  /// The session the answer is about, or the track configuration for a
  /// driver's progress there.
  TextColumn get ownerId => text()();

  TextColumn get key => text()();

  /// The `computed_at` of the session's summary when this was fetched. A
  /// session analysed again since has a later one, which is what makes the row
  /// outdated.
  DateTimeColumn get computedAt => dateTime().nullable()();

  /// Gzipped JSON: a session's telemetry is megabytes as text and a few
  /// hundred kilobytes like this.
  BlobColumn get body => blob()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{ownerId, key};
}
