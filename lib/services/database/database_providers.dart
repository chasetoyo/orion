import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'drift/app_database.dart';
import 'drift/drift_recording_store.dart';
import 'drift/drift_session_store.dart';
import 'drift/drift_track_store.dart';
import 'recording_store.dart';
import 'session_store.dart';
import 'track_store.dart';

/// The open database. Closed when the scope is torn down.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((
  Ref ref,
) {
  final AppDatabase database = AppDatabase();
  ref.onDispose(database.close);
  return database;
}, name: 'appDatabase');

/// **The swap point.** Features depend on [TrackStore]; only this line knows
/// the engine is drift. Tests override it with an in-memory implementation.
final Provider<TrackStore> trackStoreProvider = Provider<TrackStore>(
  (Ref ref) => DriftTrackStore(ref.watch(appDatabaseProvider)),
  name: 'trackStore',
);

/// **The swap point.** Features depend on [SessionStore]; only this line
/// knows the engine is drift.
final Provider<SessionStore> sessionStoreProvider = Provider<SessionStore>(
  (Ref ref) => DriftSessionStore(ref.watch(appDatabaseProvider)),
  name: 'sessionStore',
);

/// **The swap point.** Unlike the two above, what this one stores is not a
/// cache — a recording here is the only copy of a drive until it uploads.
final Provider<RecordingStore> recordingStoreProvider =
    Provider<RecordingStore>(
      (Ref ref) => DriftRecordingStore(ref.watch(appDatabaseProvider)),
      name: 'recordingStore',
    );
