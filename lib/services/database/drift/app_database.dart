import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'session_tables.dart';
import 'track_tables.dart';

part 'app_database.g.dart';

/// The on-device database.
///
/// Everything in here is a cache of server-owned data — tracks, sessions,
/// laps, samples all included. Telemetry did arrive (schema v2) without this
/// stopping being true: sessions are created server-side by the MQTT worker
/// and are always re-fetchable from `GET /api/v1/sessions`, so `onUpgrade`
/// below is still allowed to drop and rebuild rather than migrate in place.
/// That changes the day anything on-device is authored locally — a draft
/// note, an offline-recorded session — rather than only ever synced down.
@DriftDatabase(
  tables: <Type>[
    TrackRows,
    TrackConfigRows,
    SessionRows,
    SessionSummaryRows,
    LapRows,
    SampleRows,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: _databaseName));

  /// In-memory, for tests. Still needs a native SQLite on the host running
  /// `flutter test`.
  AppDatabase.memory() : super(NativeDatabase.memory());

  static const String _databaseName = 'raceline';

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) => m.createAll(),
    onUpgrade: (Migrator m, int from, int to) async {
      // Safe only while every table is a discardable cache: dropping and
      // recreating costs one re-sync, never data loss. See the class doc
      // above for when this stops being true.
      await m.drop(sampleRows);
      await m.drop(lapRows);
      await m.drop(sessionSummaryRows);
      await m.drop(sessionRows);
      await m.drop(trackConfigRows);
      await m.drop(trackRows);
      await m.createAll();
    },
  );
}
