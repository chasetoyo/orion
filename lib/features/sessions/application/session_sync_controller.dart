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
/// **There is no summary backfill here.** Each listed session arrives with the
/// card projection a row renders, so a page of twenty sessions is one request
/// rather than twenty-one — each of the twenty having re-verified a token over
/// a mobile round trip for a best lap and a score. The full analysis is still
/// one call per session, made once, when a driver actually opens one.
///
/// **And there is no delta.** Every sync is a complete listing written with
/// [SessionStore.replaceAll], which is what makes a deletion visible. The list
/// endpoint hard-filters `deleted = false` and never sends a tombstone, so a
/// session removed on another device is simply *absent* from an `updated_after`
/// response — indistinguishable from one that hasn't changed. Tracks can live
/// with that, because a shared catalog of thousands of rows is worth an
/// incremental sync and nobody deletes a track from under you. Sessions are the
/// driver's own, they are few, and the driver deletes them from this very list:
/// a pull-to-refresh that leaves a deleted row sitting there reads as the
/// delete having failed. Correctness on that is worth re-listing a page.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _lastSyncedKey = 'sessions.lastSyncedAt';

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
      switch (await _fetchAll()) {
        case Err<List<ApiSession>>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);

        case Ok<List<ApiSession>>(value: final List<ApiSession> sessions):
          await _store.replaceAll(sessions);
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

  /// Walks the paginated endpoint to the end. There is no total count to page
  /// against — same as tracks — so a short page is the only signal that it
  /// was the last one.
  Future<Result<List<ApiSession>>> _fetchAll() async {
    final List<ApiSession> collected = <ApiSession>[];
    int offset = 0;

    while (true) {
      final Result<ApiSessionPage> page = await _api.listSessions(
        offset: offset,
      );

      switch (page) {
        case Err<ApiSessionPage>(:final AppFailure failure):
          // Partial results are discarded, and here that matters more than it
          // used to: a half-walked listing written with `replaceAll` would
          // delete every session the walk hadn't reached yet.
          return Err<List<ApiSession>>(failure);

        case Ok<ApiSessionPage>(value: final ApiSessionPage value):
          collected.addAll(value.sessions);
          if (value.sessions.length < SessionsApi.pageSize) {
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
}

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
