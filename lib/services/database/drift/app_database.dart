import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'track_tables.dart';

part 'app_database.g.dart';

/// The on-device database.
///
/// Everything in here is a cache of server-owned data today. When telemetry
/// arrives — sessions, laps, samples — that stops being true, and the upgrade
/// strategy below has to become a real migration rather than a rebuild.
@DriftDatabase(tables: <Type>[TrackRows, TrackConfigRows])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: _databaseName));

  /// In-memory, for tests. Still needs a native SQLite on the host running
  /// `flutter test`.
  AppDatabase.memory() : super(NativeDatabase.memory());

  static const String _databaseName = 'raceline';

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) => m.createAll(),
    onUpgrade: (Migrator m, int from, int to) async {
      // Safe only while every table is a discardable cache: dropping and
      // recreating costs one re-sync. Revisit before adding session data.
      await m.drop(trackConfigRows);
      await m.drop(trackRows);
      await m.createAll();
    },
  );
}
