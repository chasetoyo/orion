import '../api/models/api_session.dart';
import 'stored_session.dart';

/// One session and the answers kept about it: all that a session's screens read.
///
/// Apart from [SessionStore] because another driver's session has these too, and
/// is never written to the phone.
abstract interface class SavedSessions {
  Future<StoredSession?> sessionById(String id);

  /// The full analysis for one session, from `GET /sessions/{id}/summary`.
  ///
  /// Marks the row detailed, which is what stops the summary screen fetching it
  /// again on every visit.
  Future<void> upsertSummary(String sessionId, ApiSessionSummary summary);

  /// The answer saved for [ownerId] under [key], or null when there is none.
  Future<SavedResponse?> savedResponse(String ownerId, String key);

  /// What is saved for [ownerId], as key to [SavedResponse.computedAt], without
  /// unpacking any of it.
  Future<Map<String, DateTime?>> savedKeys(String ownerId);

  /// Saves a decoded JSON [body], replacing any earlier one.
  Future<void> saveResponse(
    String ownerId,
    String key,
    Object? body, {
    DateTime? computedAt,
  });
}

/// The app's entire dependency on local persistence for sessions and
/// everything saved about them.
///
/// Same rule as tracks: `package:drift` is importable only under
/// `services/database/drift/`. Features take this interface, so tests run
/// against an in-memory implementation without a native SQLite build.
abstract interface class SessionStore implements SavedSessions {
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
  /// Everything saved about a session that vanished goes with it. For the rest,
  /// embedded projections are upserted as in [upsertSessions].
  Future<void> replaceAll(List<ApiSession> sessions);

  /// Applies one page of the change feed in one transaction: [upserts] are
  /// written as [upsertSessions] writes them, and [deletedIds] are removed
  /// with everything saved under them.
  ///
  /// A session deleted on another device arrives here as an id, which is the
  /// only way this device can learn it is gone without re-downloading the
  /// whole list.
  Future<void> applyChanges(List<ApiSession> upserts, List<String> deletedIds);

  /// Every stored session, with track/config name and summary already joined
  /// in, re-emitting whenever any of the four backing tables changes.
  Stream<List<StoredSession>> watchSessions();

  /// Removes one session and everything hanging off it.
  ///
  /// Local only — the caller deletes server-side first, so this never runs for
  /// a session the account still holds.
  Future<void> deleteSession(String id);

  Future<int> count();

  Future<void> clear();
}

/// A server answer as it was saved.
typedef SavedResponse = ({Object? body, DateTime? computedAt});
