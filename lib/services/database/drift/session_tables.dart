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
@DataClassName('SessionSummaryRow')
class SessionSummaryRows extends Table {
  /// The summary row's own id, kept for parity with the wire model. Not the
  /// primary key here.
  TextColumn get id => text()();

  TextColumn get sessionId => text().references(SessionRows, #id)();

  IntColumn get bestLapMs => integer().nullable()();

  IntColumn get avgLapMs => integer().nullable()();

  IntColumn get lapCount => integer().nullable()();

  /// Sum of racing-lap durations, not wall-clock session length.
  IntColumn get totalTimeMs => integer().nullable()();

  RealColumn get topSpeedMph => real().nullable()();

  /// 3-axis magnitude including gravity — see `ApiSessionSummary.topAccelG`.
  RealColumn get topAccelG => real().nullable()();

  /// All four scores are 0–10.
  RealColumn get scoreOverall => real().nullable()();

  RealColumn get scorePerformance => real().nullable()();

  RealColumn get scoreConsistency => real().nullable()();

  RealColumn get scoreHandling => real().nullable()();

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
