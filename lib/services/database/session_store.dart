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
  /// card projection each session carries.** Idempotent — an offset-paginated
  /// page can hand back a row already held, so a repeat may not fail.
  ///
  /// A projection never demotes a summary already fetched in full: it writes
  /// its own handful of columns and leaves the rest of the row alone. See
  /// [StoredSessionSummary.isDetailed].
  Future<void> upsertSessions(List<ApiSession> sessions);

  /// Replaces the session catalog atomically. **This is how the app learns a
  /// session was deleted** — no listing ever reports one, so an absence is the
  /// only evidence there is, and it counts only against a complete response.
  /// Every session sync goes through here for that reason.
  ///
  /// Only [SessionRows] is replaced — the embedded projections are upserted as
  /// in [upsertSessions]. Cached summaries, laps and samples for a session that
  /// vanished upstream are left behind as harmless orphans, keyed by a session
  /// id nothing will ever join against again, rather than paying for a
  /// cascading cleanup pass on every rebuild.
  Future<void> replaceAll(List<ApiSession> sessions);

  /// Applies one page of the change feed in one transaction: [upserts] are
  /// written as [upsertSessions] writes them, and [deletedIds] are removed
  /// with everything cached under them — summary, laps and samples.
  ///
  /// A session deleted on another device arrives here as an id, which is the
  /// only way this device can learn it is gone without re-downloading the
  /// whole list.
  Future<void> applyChanges(List<ApiSession> upserts, List<String> deletedIds);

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

  /// Removes one session and everything hanging off it.
  ///
  /// Local only — the caller deletes server-side first, so this never runs for
  /// a session the account still holds.
  Future<void> deleteSession(String id);

  Future<int> count();

  Future<void> clear();
}
