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

/// Keeps the local session catalog current.
///
/// Runs when the Sessions tab first builds, not during `bootstrap` — same
/// reasoning as `TrackSyncController`: the endpoints are authenticated and
/// there is no token yet at bootstrap.
///
/// **There is no summary backfill here any more.** Each listed session now
/// arrives with the card projection a row renders, so a page of twenty
/// sessions is one request rather than twenty-one — each of the twenty having
/// re-verified a token over a mobile round trip for a best lap and a score.
/// The full analysis is still one call per session, made once, when a driver
/// actually opens one.
///
/// Like tracks, the sync has two modes, and for the same reason:
///
/// * **Delta** — `updated_after`, upserting by id. Covers analysis as well as
///   edits, since a summary write touches its session's `updated_at` in the
///   same transaction, so a re-scored session comes back down.
/// * **Full rebuild** — no `updated_after`, [SessionStore.replaceAll]. **The
///   only thing that can notice a deletion**: every response hard-filters
///   `deleted = false`, so an absent session in a delta means *unchanged* far
///   more often than *gone*, and nothing but a complete listing can tell those
///   apart.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _lastSyncedKey = 'sessions.lastSyncedAt';
  static const String _lastFullSyncKey = 'sessions.lastFullSyncAt';
  static const String _syncedThroughKey = 'sessions.syncedThrough';

  /// How often to rebuild the catalog from scratch, and so how long a session
  /// deleted on another device can linger here.
  ///
  /// Daily where tracks is weekly, because these rows are the driver's own and
  /// they delete them from this very list — a session removed on a phone and
  /// still listed on a tablet a week later reads as the delete having failed.
  static const Duration fullResyncInterval = Duration(days: 1);

  /// How far the first delta after a full rebuild is backdated.
  ///
  /// A full listing carries no `synced_through` — it made no claim about a
  /// starting point, so it has none to hand back — which leaves the next sync
  /// with nothing to send. The seed comes from the newest `updated_at` just
  /// stored, and is backed off hard before it is sent, because that timestamp
  /// is exactly what must never be used as a watermark: `updated_at` is
  /// assigned at transaction start, so a write committing after the rebuild's
  /// read can carry a stamp before it and would be stepped over for good.
  ///
  /// Five minutes against a server overlap of two seconds is not a guess at
  /// the inversion's size but a refusal to depend on one. The cost is that the
  /// first delta re-delivers whatever changed in those five minutes, which
  /// upserting by id absorbs; from the response on, the server's own watermark
  /// takes over and this is never consulted again.
  static const Duration _watermarkSeedBackoff = Duration(minutes: 5);

  bool _running = false;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  SessionStore get _store => ref.read(sessionStoreProvider);

  SessionsApi get _api => ref.read(sessionsApiProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionSyncState build() => const SessionSyncState();

  /// Brings the catalog up to date. Safe to call repeatedly; overlapping calls
  /// are ignored rather than queued.
  Future<void> sync({DateTime? now}) async {
    if (_running) return;
    _running = true;
    state = const SessionSyncState(isSyncing: true);

    final DateTime moment = now ?? DateTime.now().toUtc();
    try {
      final DateTime? watermark = _parse(_prefs.getString(_syncedThroughKey));
      final bool wantsFull = watermark == null || await _needsFullSync(moment);

      final Result<_SessionSync> fetched = await _fetchAll(
        updatedAfter: wantsFull ? null : watermark,
      );

      switch (fetched) {
        case Err<_SessionSync>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);
          return;

        case Ok<_SessionSync>(value: final _SessionSync fetch):
          if (wantsFull) {
            await _store.replaceAll(fetch.sessions);
            await _prefs.setString(_lastFullSyncKey, moment.toIso8601String());
            await _seedWatermark();
          } else if (fetch.sessions.isNotEmpty) {
            // An empty delta means nothing changed; writing anything at all
            // would churn the stream that every session screen watches.
            await _store.upsertSessions(fetch.sessions);
          }
          if (fetch.syncedThrough case final DateTime advanced) {
            await _prefs.setString(
              _syncedThroughKey,
              advanced.toIso8601String(),
            );
          }
          await _prefs.setString(_lastSyncedKey, moment.toIso8601String());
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

  /// A cold start rebuilds, and so does a catalog that hasn't been rebuilt
  /// within [fullResyncInterval]. Both are measured against stored state
  /// rather than against this run, so a rebuild missed while the app was shut
  /// happens at the next launch instead of being skipped.
  Future<bool> _needsFullSync(DateTime now) async {
    if (await _store.count() == 0) return true;

    final DateTime? lastFull = _parse(_prefs.getString(_lastFullSyncKey));
    if (lastFull == null) return true;
    return now.difference(lastFull) >= fullResyncInterval;
  }

  /// Gives the next sync something to send, after a rebuild that came back
  /// without a watermark of its own — see [_watermarkSeedBackoff].
  ///
  /// An empty catalog seeds nothing: there is no `updated_at` to back off
  /// from, and the next sync rebuilding a second time costs one empty page.
  Future<void> _seedWatermark() async {
    final DateTime? newest = await _store.latestUpdatedAt();
    if (newest == null) return;
    await _prefs.setString(
      _syncedThroughKey,
      newest.subtract(_watermarkSeedBackoff).toIso8601String(),
    );
  }

  /// Walks the paginated endpoint to the end. There is no total count to page
  /// against — same as tracks — so a short page is the only signal that it
  /// was the last one.
  Future<Result<_SessionSync>> _fetchAll({DateTime? updatedAfter}) async {
    final List<ApiSession> collected = <ApiSession>[];
    DateTime? watermark;
    int offset = 0;

    while (true) {
      final Result<ApiSessionPage> page = await _api.listSessions(
        updatedAfter: updatedAfter,
        offset: offset,
      );

      switch (page) {
        case Err<ApiSessionPage>(:final AppFailure failure):
          // Partial results are discarded: half a catalog written over a full
          // one is worse than a stale but complete one.
          return Err<_SessionSync>(failure);

        case Ok<ApiSessionPage>(value: final ApiSessionPage value):
          collected.addAll(value.sessions);
          // The watermark is per page, built from the rows that page actually
          // returned, so a walk keeps the furthest one rather than whichever
          // page happened to be last. Taking the maximum says that outright
          // instead of leaning on the delta's ascending order to make the two
          // the same thing.
          watermark = _later(watermark, value.syncedThrough);
          if (value.sessions.length < SessionsApi.pageSize) {
            return Ok<_SessionSync>((
              sessions: _deduplicate(collected),
              syncedThrough: watermark,
            ));
          }
          offset += SessionsApi.pageSize;
      }
    }
  }

  /// Offset pagination can return the same session on two pages if rows shift
  /// between requests, and an incremental sync re-delivers a row or two on
  /// purpose. Later wins — same reasoning as tracks.
  static List<ApiSession> _deduplicate(List<ApiSession> sessions) {
    final Map<String, ApiSession> byId = <String, ApiSession>{};
    for (final ApiSession entry in sessions) {
      byId[entry.id] = entry;
    }
    return byId.values.toList();
  }

  static DateTime? _later(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return b.isAfter(a) ? b : a;
  }

  static DateTime? _parse(String? raw) =>
      raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}

/// What one walk of the list endpoint came back with.
typedef _SessionSync = ({List<ApiSession> sessions, DateTime? syncedThrough});

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
