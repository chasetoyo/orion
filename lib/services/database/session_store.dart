import '../api/models/api_session.dart';
import 'stored_session.dart';

/// The app's entire dependency on local persistence for sessions, laps and
/// telemetry samples.
///
/// Same rule as tracks: `package:drift` is importable only under
/// `services/database/drift/`. Features take this interface, so tests run
/// against an in-memory implementation without a native SQLite build.
abstract interface class SessionStore {
  /// Merges a synced page into whatever is already stored. Idempotent — an
  /// offset-paginated page repeated across a sync must not fail.
  Future<void> upsertSessions(List<ApiSession> sessions);

  /// Replaces the session catalog atomically, same role as
  /// `TrackStore.replaceAll` in the weekly full resync that exists because
  /// deletions are invisible to `GET /api/v1/sessions`.
  ///
  /// Only [SessionRows] is replaced. Cached summaries, laps and samples for a
  /// session that vanished upstream are left behind as harmless orphans —
  /// they're keyed by a session id nothing will ever join against again —
  /// rather than paying for a cascading cleanup pass on every rebuild.
  Future<void> replaceAll(List<ApiSession> sessions);

  /// One row, replacing whatever summary was cached for this session.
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

  /// Closed/historical sessions with no cached summary yet — what
  /// `SessionSyncController` fetches `/summary` for, bounded to a handful
  /// concurrently.
  Future<Set<String>> sessionIdsMissingSummary();

  /// Used to tell a cold start from a warm one.
  /// Removes one session and everything hanging off it.
  ///
  /// Local only — the caller deletes server-side first, so this never runs for
  /// a session the account still holds.
  Future<void> deleteSession(String id);

  Future<int> count();

  Future<void> clear();
}
