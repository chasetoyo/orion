import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'recording_tables.dart';
import 'session_tables.dart';
import 'track_tables.dart';

part 'app_database.g.dart';

/// The on-device database.
///
/// It holds two kinds of table, and they are governed by opposite rules:
///
/// * **Cache** — [TrackRows], [TrackConfigRows], [SessionRows],
///   [SessionSummaryRows], [SavedResponseRows]. Copies of server-owned data,
///   all re-fetchable, but only with a signal: dropping them on an app update
///   empties the app for a driver at a track without one.
/// * **Locally authored** — [RecordedSessionRows], [RecordedLapRows],
///   [RecordedSampleRows]. A session recorded at a track and not yet uploaded
///   exists *only* here. Dropping them destroys a drive that cannot be
///   recovered from anywhere.
///
/// Schema v2 and earlier were cache-only, and `onUpgrade` was allowed to drop
/// and rebuild everything. Schema v3 introduced the recording tables and ended
/// that. From v24 the caches are kept across upgrades too, since opened
/// sessions are meant to work offline: a new column needs its own `addColumn`
/// step, on any table.
@DriftDatabase(
  tables: <Type>[
    TrackRows,
    TrackConfigRows,
    SessionRows,
    SessionSummaryRows,
    SavedResponseRows,
    RecordedSessionRows,
    RecordedLapRows,
    RecordedSampleRows,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: _databaseName));

  /// In-memory, for tests. Still needs a native SQLite on the host running
  /// `flutter test`.
  AppDatabase.memory() : super(NativeDatabase.memory());

  static const String _databaseName = 'orion';

  @override
  int get schemaVersion => 25;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) => m.createAll(),
    onUpgrade: (Migrator m, int from, int to) async {
      // Until v23 every upgrade rebuilt the caches, so a file older than that
      // may hold any past shape of them. Newer files keep theirs.
      if (from < 23) {
        await m.drop(sessionSummaryRows);
        await m.drop(sessionRows);
        await m.drop(trackConfigRows);
        await m.drop(trackRows);

        // Recreated one by one rather than with `createAll()`. `createAll`
        // walks every schema entity including the recording tables' index, and
        // `CREATE INDEX` has no "if not exists" here — so once a table
        // survives a migration instead of being dropped, `createAll` throws on
        // open and bricks the app.
        await m.createTable(trackRows);
        await m.createTable(trackConfigRows);
        await m.createTable(sessionRows);
        await m.createTable(sessionSummaryRows);
      }

      // v24 keeps laps and telemetry as saved responses instead of rows.
      if (from < 24) {
        await customStatement('DROP TABLE IF EXISTS sample_rows');
        await customStatement('DROP TABLE IF EXISTS lap_rows');
        await m.createTable(savedResponseRows);
      }

      // v25 adds who can see a session. Before v23 the table was just rebuilt
      // with it.
      if (from >= 23 && from < 25) {
        await m.addColumn(sessionRows, sessionRows.visibility);
      }

      // The recording tables arrive here only for a device coming from a
      // schema that predates them. On any later hop they already exist, hold
      // the only copy of a drive, and are left strictly alone.
      //
      // Nothing above may ever drop them. If one needs a new column, add an
      // `m.addColumn` step guarded on `from` — never a drop-and-recreate.
      if (from < 3) {
        await m.createTable(recordedSessionRows);
        await m.createTable(recordedSampleRows);
        await m.create(recordedSampleRecordingLapIdx);
      }

      // v4 gave recorded samples their OBD columns. Added, never recreated —
      // the tables above hold drives that exist nowhere else, and a device
      // arriving here from v3 has real sessions waiting to upload in them.
      if (from >= 3 && from < 4) {
        await m.addColumn(recordedSampleRows, recordedSampleRows.obd);
        await m.addColumn(recordedSampleRows, recordedSampleRows.obdUpdate);
      }

      // v8 gave recordings a session type. Same rule: added, never recreated.
      // The column's `circuit` default is what backfills the rows already in
      // there — they were all circuit sessions, because until v8 nothing else
      // could be recorded — so an unuploaded drive keeps a type the server
      // will accept rather than becoming a 400 nobody can fix.
      if (from >= 3 && from < 8) {
        await m.addColumn(recordedSessionRows, recordedSessionRows.sessionType);
      }

      // v12 gave recordings their own lap table, so the exact times the device
      // measured can be uploaded instead of the server guessing them back out
      // of sample bounds. Created, never dropped — and unconditional on the
      // branch above, since a device arriving from before v3 needs it too.
      //
      // A recording already waiting to upload gets no rows here and none can
      // be invented for it: its crossings were never written down. It uploads
      // exactly as it would have before, which is what omitting `laps` means
      // to Perseus.
      if (from < 12) {
        await m.createTable(recordedLapRows);
      }

      // v17 moved the cached lap and sample times to milliseconds too. Nothing
      // to convert: every upgrade already drops and refetches those tables, and
      // an empty cache makes the next sync a full one.
      //
      // v16 moved the recording timestamps from whole seconds to milliseconds,
      // so sub-second sample times survive. Existing rows are rescaled in place
      // rather than rebuilt: they are drives waiting to upload. Tables created
      // earlier in this same run already use the new unit, so only those that
      // existed at `from` are touched.
      if (from >= 3 && from < 16) {
        await customStatement(
          'UPDATE recorded_session_rows SET started_at = started_at * 1000, '
          'ended_at = ended_at * 1000, created_at = created_at * 1000',
        );
        await customStatement(
          'UPDATE recorded_sample_rows SET recorded_at = recorded_at * 1000',
        );
      }
      if (from >= 12 && from < 16) {
        await customStatement(
          'UPDATE recorded_lap_rows SET started_at = started_at * 1000, '
          'ended_at = ended_at * 1000',
        );
      }
    },
  );
}
