import '../api/models/api_session.dart';
import 'stored_session.dart';

/// The app's entire dependency on local persistence for sessions, laps and
/// telemetry samples.
///
/// Same rule as tracks: `package:drift` is importable only under
/// `services/database/drift/`. Features take this interface, so tests run
/// against an in-memory implementation without a native SQLite build.
abstract interface class SessionStore {
  /// Merges a synced page into whatever is already stored, **including the
  /// card projection each session carries.** Idempotent — an incremental sync
  /// deliberately re-delivers rows already held, and an offset-paginated page
  /// can repeat one, so neither may fail.
  ///
  /// A projection never demotes a summary already fetched in full: it writes
  /// its own handful of columns and leaves the rest of the row alone. See
  /// [StoredSessionSummary.isDetailed].
  Future<void> upsertSessions(List<ApiSession> sessions);

  /// Replaces the session catalog atomically, same role as
  /// `TrackStore.replaceAll`: it is the only thing that can notice a deletion,
  /// because no listing and no delta ever reports one.
  ///
  /// Only [SessionRows] is replaced — the embedded projections are upserted as
  /// in [upsertSessions]. Cached summaries, laps and samples for a session that
  /// vanished upstream are left behind as harmless orphans, keyed by a session
  /// id nothing will ever join against again, rather than paying for a
  /// cascading cleanup pass on every rebuild.
  Future<void> replaceAll(List<ApiSession> sessions);

  /// The full analysis for one session, from `GET /sessions/{id}/summary`.
  ///
  /// Marks the row detailed, which is what stops the summary screen fetching it
  /// again on every visit.
  Future<void> upsertSummary(String sessionId, ApiSessionSummary summary);

  /// Replaces every lap for [sessionId] wholesale — laps have no tombstone
  /// either, so anything not in this payload no longer exists.
  Future<void> upsertLaps(String sessionId, List<ApiLap> laps);

  /// Replaces every sample for one `(sessionId, lapNumber)` pair. Scoped to a
  /// single lap deliberately: nothing should ever fetch or store a whole
  /// session's samples in one call.
  Future<void> upsertSamples(
    String sessionId,
    int lapNumber,
    List<ApiTelemetrySample> samples,
  );

  /// Every stored session, with track/config name and summary already joined
  /// in, re-emitting whenever any of the four backing tables changes.
  Stream<List<StoredSession>> watchSessions();

  Future<StoredSession?> sessionById(String id);

  Future<List<StoredLap>> lapsFor(String sessionId);

  Future<List<StoredSample>> samplesFor(String sessionId, int lapNumber);

  /// The newest `updated_at` held locally, or null when nothing is stored.
  ///
  /// **Not a sync watermark.** A row's `updated_at` is assigned at transaction
  /// start, so a write that commits after a read can carry a timestamp before
  /// the newest row in it — sending this as `updated_after` would step over
  /// that write permanently. The server's own `synced_through` is the
  /// watermark; this only seeds the first delta after a full rebuild, and is
  /// backdated well past the inversion before it is sent.
  Future<DateTime?> latestUpdatedAt();

  /// Removes one session and everything hanging off it.
  ///
  /// Local only — the caller deletes server-side first, so this never runs for
  /// a session the account still holds.
  Future<void> deleteSession(String id);

  Future<int> count();

  Future<void> clear();
}
