import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/session_store.dart';

@immutable
class SessionSyncState {
  const SessionSyncState({this.isSyncing = false, this.failure});

  final bool isSyncing;

  /// The last sync failure, if any. Never blocks the list — stored sessions
  /// are still shown; this only drives a quiet notice.
  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionSyncState &&
          other.isSyncing == isSyncing &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(isSyncing, failure);
}

/// Keeps the local session catalog current, and backfills summaries for
/// sessions that don't have one cached.
///
/// Runs when the Sessions tab first builds, not during `bootstrap` — same
/// reasoning as `TrackSyncController`: the endpoints are authenticated and
/// there is no token yet at bootstrap.
///
/// One deliberate departure from the tracks pattern: `GET /api/v1/sessions`
/// has no `updated_after`, so **every fetch already returns the complete,
/// current session list** — there is no narrower query to ask for. That
/// removes the reason tracks needs an incremental-vs-full split: this
/// controller always writes with [SessionStore.replaceAll], which is exactly
/// as cheap as a merge-only upsert once the network round-trip has already
/// happened, and it catches a session deleted upstream on the very next sync
/// rather than waiting out a weekly interval. There is no `lastFullSyncAt`
/// watermark here for that reason.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _lastSyncedKey = 'sessions.lastSyncedAt';

  /// How many `/summary` requests run at once. Bounded so opening the tab
  /// after a long gap — dozens of newly-closed sessions with nothing cached —
  /// doesn't fire a request per row.
  static const int _maxConcurrentSummaryFetches = 6;

  bool _running = false;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  SessionStore get _store => ref.read(sessionStoreProvider);

  SessionsApi get _api => ref.read(sessionsApiProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionSyncState build() => const SessionSyncState();

  /// Brings the catalog up to date, then backfills missing summaries. Safe to
  /// call repeatedly; overlapping calls are ignored rather than queued.
  Future<void> sync({DateTime? now}) async {
    if (_running) return;
    _running = true;
    state = const SessionSyncState(isSyncing: true);

    final DateTime moment = now ?? DateTime.now().toUtc();
    try {
      final Result<List<ApiSession>> fetched = await _fetchAll();

      switch (fetched) {
        case Err<List<ApiSession>>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);
          return;

        case Ok<List<ApiSession>>(:final List<ApiSession> value):
          await _store.replaceAll(value);
          await _prefs.setString(_lastSyncedKey, moment.toIso8601String());
          await _fetchMissingSummaries();
          state = const SessionSyncState();
      }
    } finally {
      _running = false;
    }
  }

  /// Pull-to-refresh's entry point. Same as [sync], but throttled: a pull
  /// inside the cooldown still gives the gesture its usual feedback — it just
  /// never touches the network the user hit moments ago.
  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(moment)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await sync(now: moment);
  }

  /// Walks the paginated endpoint to the end. There is no total count to page
  /// against — same as tracks — so a short page is the only signal that it
  /// was the last one.
  Future<Result<List<ApiSession>>> _fetchAll() async {
    final List<ApiSession> collected = <ApiSession>[];
    int offset = 0;

    while (true) {
      final Result<List<ApiSession>> page = await _api.listSessions(
        offset: offset,
      );

      switch (page) {
        case Err<List<ApiSession>>(:final AppFailure failure):
          // Partial results are discarded: half a catalog written over a full
          // one is worse than a stale but complete one.
          return Err<List<ApiSession>>(failure);

        case Ok<List<ApiSession>>(:final List<ApiSession> value):
          collected.addAll(value);
          if (value.length < SessionsApi.pageSize) {
            return Ok<List<ApiSession>>(_deduplicate(collected));
          }
          offset += SessionsApi.pageSize;
      }
    }
  }

  /// Offset pagination can return the same session on two pages if rows shift
  /// between requests. Later wins — same reasoning as tracks.
  static List<ApiSession> _deduplicate(List<ApiSession> sessions) {
    final Map<String, ApiSession> byId = <String, ApiSession>{};
    for (final ApiSession entry in sessions) {
      byId[entry.id] = entry;
    }
    return byId.values.toList();
  }

  /// Fetches `/summary` for every closed/historical session with nothing
  /// cached, a handful at a time rather than one at a time or all at once.
  Future<void> _fetchMissingSummaries() async {
    final Set<String> missing = await _store.sessionIdsMissingSummary();
    if (missing.isEmpty) return;

    final List<String> ids = missing.toList();
    for (int i = 0; i < ids.length; i += _maxConcurrentSummaryFetches) {
      final Iterable<String> batch = ids
          .skip(i)
          .take(_maxConcurrentSummaryFetches);
      await Future.wait(batch.map(_fetchSummary));
    }
  }

  /// A summary that isn't ready, or a summary request that fails outright,
  /// both leave the session summary-less for this sync — retried next time,
  /// never surfaced as *the* sync failure. One flaky or still-computing
  /// summary must not put a notice on a screen that otherwise loaded fine.
  Future<void> _fetchSummary(String sessionId) async {
    final Result<ApiSessionSummary?> result = await _api.summary(sessionId);
    switch (result) {
      case Ok<ApiSessionSummary?>(value: final ApiSessionSummary? summary)
          when summary != null:
        await _store.upsertSummary(sessionId, summary);
      case Ok<ApiSessionSummary?>():
      case Err<ApiSessionSummary?>():
        break;
    }
  }
}

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
