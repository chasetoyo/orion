import 'package:drift/drift.dart';

/// A UTC instant as milliseconds since the epoch.
///
/// Drift's own `DateTime` storage is whole seconds, which collapsed every
/// sample taken within the same second onto one timestamp. These columns hold
/// a drive that exists nowhere else, and the server derives lap durations from
/// the sample times, so they keep the millisecond the provider reported.
class EpochMillisConverter extends TypeConverter<DateTime, int> {
  const EpochMillisConverter();

  @override
  DateTime fromSql(int fromDb) =>
      DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);

  @override
  int toSql(DateTime value) => value.millisecondsSinceEpoch;
}

/// A session recorded on this device and not yet accepted by the server.
///
/// **The first tables in this database that are not a cache.** Every other
/// table holds a copy of something the server owns and can re-send; these hold
/// the only copy of a drive that happened. Nothing re-fetches them, so
/// `AppDatabase.onUpgrade` must never drop them — see the migration comment
/// there, which this file is the reason for.
///
/// A recording is deleted only after the server has confirmed it: once
/// `POST /sessions/backfill` returns, the session arrives back through the
/// ordinary sessions sync and this row has nothing left to say.
@DataClassName('RecordedSessionRow')
class RecordedSessionRows extends Table {
  /// Generated on-device. Not the server's session id — that arrives later, as
  /// [remoteSessionId], and only if the upload succeeds.
  TextColumn get id => text()();

  /// The layout the driver picked before arming the timer. Nullable for the
  /// same reason as on the wire: the server permits a session with no config,
  /// and a track deleted upstream shouldn't strand a recording locally.
  TextColumn get trackConfigId => text().nullable()();

  /// The discipline the driver chose before arming the timer, by its wire
  /// name. Not nullable: `POST /sessions/backfill` requires it, so a row that
  /// reached this table without one could never be uploaded.
  ///
  /// The default is what backfills rows written before this column existed —
  /// every one of them was a circuit session, because nothing else could be
  /// recorded then. Perseus defaulted its own column the same way and for the
  /// same reason.
  TextColumn get sessionType => text().withDefault(const Constant('circuit'))();

  Column<int> get startedAt => integer().map(const EpochMillisConverter())();

  /// Null while recording is still in progress. A row in this state on app
  /// start is a crashed session, and its samples are still worth uploading.
  Column<int> get endedAt =>
      integer().map(const EpochMillisConverter()).nullable()();

  /// One of [RecordingUploadState]'s names. Stored as text so an unrecognised
  /// future value round-trips through an older build rather than crashing it,
  /// the same reasoning as `SessionRows.status`.
  TextColumn get uploadState => text()();

  /// The server's session id, set once backfill has returned.
  TextColumn get remoteSessionId => text().nullable()();

  /// Why the last upload attempt failed, for the retry affordance to explain
  /// itself. Not an [AppFailure] — this crosses a process restart, and only
  /// the already-localised message survives that.
  TextColumn get failureMessage => text().nullable()();

  Column<int> get createdAt => integer().map(const EpochMillisConverter())();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// One lap, as the on-device crossing detector timed it.
///
/// **Locally authored, like the two tables either side of it.** Nothing
/// re-derives these: the interpolated crossing instant they hold exists only
/// on the device that measured it, and the server's own reconstruction from
/// sample bounds is the lossy answer this table exists to replace.
///
/// A row is written when a lap opens and completed when a crossing closes it,
/// rather than assembled at upload time, so a session the app dies in the
/// middle of still uploads exact times for the laps that were finished.
@DataClassName('RecordedLapRow')
class RecordedLapRows extends Table {
  TextColumn get recordingId => text().references(RecordedSessionRows, #id)();

  /// `0` is the out-lap. Part of the key, so a replayed crossing updates the
  /// lap it names rather than adding a second row the server would 400 on.
  IntColumn get lapNumber => integer()();

  Column<int> get startedAt => integer().map(const EpochMillisConverter())();

  /// Null until a crossing closes the lap, and null for good on the in-lap.
  Column<int> get endedAt =>
      integer().map(const EpochMillisConverter()).nullable()();

  /// The measured interval, not `endedAt - startedAt` for someone to subtract
  /// later. Null exactly when [endedAt] is.
  IntColumn get durationMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    recordingId,
    lapNumber,
  };
}

/// One GPS fix, as recorded. The shape mirrors `SampleRows` because the upload
/// payload and the playback cache describe the same thing — but these are
/// keyed to a local recording, not to a server session.
@TableIndex(
  name: 'recorded_sample_recording_lap_idx',
  columns: <Symbol>{#recordingId, #lapNumber},
)
@DataClassName('RecordedSampleRow')
class RecordedSampleRows extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get recordingId => text().references(RecordedSessionRows, #id)();

  /// `0` is the out-lap, matching the backend's own convention: Perseus
  /// excludes lap 0 from every summary statistic, so arming the timer starts
  /// lap 0 and the first start-line crossing starts lap 1.
  IntColumn get lapNumber => integer()();

  /// Seconds since the session started. Floored just above zero on upload —
  /// Go's `binding:"required"` on a float64 rejects an exact 0.0 and fails the
  /// whole request.
  RealColumn get elapsedS => real()();

  RealColumn get lat => real()();

  RealColumn get lng => real()();

  RealColumn get accuracyM => real().withDefault(const Constant(0))();

  RealColumn get altitudeM => real().withDefault(const Constant(0))();

  RealColumn get speedMph => real().withDefault(const Constant(0))();

  RealColumn get heading => real().withDefault(const Constant(0))();

  /// Longitudinal G, derived from the rate of change of speed. The device has
  /// no IMU input, so this is computed rather than measured — see
  /// `derived_acceleration.dart`.
  RealColumn get accelX => real().withDefault(const Constant(0))();

  /// Lateral G, derived from speed and the rate of change of heading. Perseus
  /// scores handling from this, so sending zeros would zero a quarter of the
  /// overall score.
  RealColumn get accelY => real().withDefault(const Constant(0))();

  /// Vertical G. Always 1.0 — gravity and nothing else, since there is no
  /// accelerometer to report anything better.
  RealColumn get accelZ => real().withDefault(const Constant(1))();

  /// Engine channels as a JSON object, or null on every sample that did not
  /// bring a fresh reading — which is most of them, since an OBD adapter
  /// answers far more slowly than fixes arrive.
  ///
  /// Stored as text rather than as columns because the channel list is the
  /// driver's to choose: a column per PID would mean a migration every time
  /// someone added one.
  TextColumn get obd => text().nullable()();

  BoolColumn get obdUpdate => boolean().withDefault(const Constant(false))();

  /// The provider's timestamp, not the moment Dart saw the fix. The server
  /// derives lap durations from these, so they are the authority.
  Column<int> get recordedAt => integer().map(const EpochMillisConverter())();
}
