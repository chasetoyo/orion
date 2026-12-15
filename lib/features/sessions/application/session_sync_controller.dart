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

/// Moves on every sync that changed the local catalog.
///
/// Views fetched live rather than cached — personal bests, progress at a
/// layout — watch it, so a session deleted or re-scored on another device
/// refetches them instead of leaving last visit's figures on screen.
final StateProvider<int> sessionDataVersionProvider = StateProvider<int>(
  (Ref ref) => 0,
  name: 'sessionDataVersion',
);

/// Keeps the local session catalog current.
///
/// Runs when the app starts and returns to the foreground (see
/// `UploadScheduler`), when the Sessions tab first builds, and on pull to
/// refresh. Not during `bootstrap`: the endpoints are authenticated and there
/// is no token yet.
///
/// **One request, from the last sync.** `GET /sessions/changes?since=` returns
/// what was created, changed or deleted since — deletions as ids, re-scored
/// sessions as changes — so a session removed or recalculated on another device
/// reaches this one without re-listing anything. `since` is the `server_time`
/// the previous response carried, saved as given: the phone's clock is never
/// involved, so a wrong one cannot make the sync skip a change.
///
/// **When the server cannot vouch for a delta** — nothing saved yet (first run,
/// fresh sign-in), too long since the last sync for deletions to still be
/// kept, or too much changed — it says `resync_required` and the catalog is
/// rebuilt from the full listing. There is no schedule for that: a rebuild
/// happens when the server says the delta is unsafe, not on a timer.
///
/// **There is no summary backfill here.** Each session arrives with the brief a
/// row renders. The full analysis is one call per session, made when a driver
/// opens one. When a brief arrives stamped later than the cached analysis, the
/// store demotes the cached copy so that call is made again.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _sinceKey = 'sessions.changeSince';

  bool _running = false;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  SessionStore get _store => ref.read(sessionStoreProvider);
  SessionsApi get _api => ref.read(sessionsApiProvider);
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionSyncState build() => const SessionSyncState();

  Future<void> sync() async {
    if (_running) return;
    _running = true;
    state = const SessionSyncState(isSyncing: true);
    try {
      switch (await _run()) {
        case Err<bool>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);
        case Ok<bool>(value: final bool changed):
          if (changed) ref.read(sessionDataVersionProvider.notifier).state++;
          state = const SessionSyncState();
      }
    } finally {
      _running = false;
    }
  }

  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(moment)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await sync();
  }

  Future<Result<bool>> _run() async {
    // A saved time over an empty catalog is a cache that was wiped — a schema
    // upgrade rebuilds the database — and a delta onto nothing would leave the
    // driver with only what changed lately. An account that truly has no
    // sessions pays for one empty list.
    final DateTime? since = await _store.count() == 0 ? null : _readSince();
    switch (await _api.sessionChanges(since: since)) {
      case Err<ApiSessionChanges>(:final AppFailure failure):
        return Err<bool>(failure);
      case Ok<ApiSessionChanges>(:final ApiSessionChanges value):
        if (value.resyncRequired) return _rebuild(value.serverTime);
        await _store.applyChanges(value.sessions, value.deletedIds);
        await _writeSince(value.serverTime);
        return Ok<bool>(
          value.sessions.isNotEmpty || value.deletedIds.isNotEmpty,
        );
    }
  }

  /// Replaces the catalog with what is live.
  ///
  /// [serverTime] came with the request that asked for the rebuild, so it is
  /// from before the listing began: anything that changes while the pages are
  /// being read is inside the next delta. Nothing is written until every page
  /// is in — a half-walked listing written with `replaceAll` would delete every
  /// session it hadn't reached.
  Future<Result<bool>> _rebuild(DateTime? serverTime) async {
    switch (await _fetchAll()) {
      case Err<List<ApiSession>>(:final AppFailure failure):
        return Err<bool>(failure);
      case Ok<List<ApiSession>>(value: final List<ApiSession> sessions):
        await _store.replaceAll(sessions);
        await _writeSince(serverTime);
        return const Ok<bool>(true);
    }
  }

  Future<Result<List<ApiSession>>> _fetchAll() async {
    final List<ApiSession> collected = <ApiSession>[];
    int offset = 0;
    while (true) {
      final Result<ApiSessionPage> page = await _api.listSessions(
        offset: offset,
      );
      switch (page) {
        case Err<ApiSessionPage>(:final AppFailure failure):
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

  static List<ApiSession> _deduplicate(List<ApiSession> sessions) {
    final Map<String, ApiSession> byId = <String, ApiSession>{};
    for (final ApiSession entry in sessions) {
      byId[entry.id] = entry;
    }
    return byId.values.toList();
  }

  DateTime? _readSince() =>
      DateTime.tryParse(_prefs.getString(_sinceKey) ?? '');

  /// A response without a `server_time` leaves nothing to resume from, so the
  /// next sync asks for a rebuild rather than guessing a time.
  Future<void> _writeSince(DateTime? serverTime) async {
    if (serverTime == null) {
      await _prefs.remove(_sinceKey);
      return;
    }
    await _prefs.setString(_sinceKey, serverTime.toUtc().toIso8601String());
  }
}

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
