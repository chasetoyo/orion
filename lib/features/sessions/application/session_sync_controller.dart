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
/// Views fetched live rather than cached — progress at a layout — watch it, so a session deleted or re-scored on another device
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
/// kept, or too many were deleted — it says `resync_required` and the catalog is
/// rebuilt from the full listing. There is no schedule for that: a rebuild
/// happens when the server says the delta is unsafe, not on a timer. A delta
/// of any size is paged by a cursor and applied page by page.
///
/// **There is no summary backfill here.** Each session arrives with the brief a
/// row renders. The full analysis is one call per session, made when a driver
/// opens one. When a brief arrives stamped later than the cached analysis, the
/// store demotes the cached copy so that call is made again.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _sinceKey = 'sessions.changeSince';

  bool _running = false;

  /// The sync under way, for [syncFresh] to wait out.
  Future<void>? _current;

  /// Moves when sign-out invalidates this, so a sync already waiting on the
  /// network can tell that its answer belongs to an account that has left.
  int _generation = 0;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  SessionStore get _store => ref.read(sessionStoreProvider);
  SessionsApi get _api => ref.read(sessionsApiProvider);
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionSyncState build() {
    ref.onDispose(() {
      _generation++;
      _running = false;
    });
    return const SessionSyncState();
  }

  Future<void> sync() async {
    if (_running) return;
    await (_current = _sync());
  }

  /// A sync that starts after this call.
  ///
  /// For a caller that has just changed something on the server: a sync
  /// already under way may have been answered before the change.
  Future<void> syncFresh() async {
    while (_running) {
      await _current;
    }
    await sync();
  }

  Future<void> _sync() async {
    _running = true;
    final int generation = _generation;
    state = const SessionSyncState(isSyncing: true);
    try {
      final Result<bool> result = await _run(generation);
      if (generation != _generation) return;
      switch (result) {
        case Err<bool>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);
        case Ok<bool>(value: final bool changed):
          if (changed) ref.read(sessionDataVersionProvider.notifier).state++;
          state = const SessionSyncState();
      }
    } finally {
      if (generation == _generation) _running = false;
    }
  }

  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(
      moment,
      lastFailed: state.failure != null,
    )) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await sync();
  }

  Future<Result<bool>> _run(int generation) async {
    // A saved time over an empty catalog is a cache that was wiped — a schema
    // upgrade rebuilds the database — and a delta onto nothing would leave the
    // driver with only what changed lately. An account that truly has no
    // sessions pays for one empty list.
    final DateTime? since = await _store.count() == 0 ? null : _readSince();

    // Each page is applied as it arrives and the time is saved only after the
    // last: applying a row twice does nothing, so a walk that is interrupted
    // simply starts again from the saved time.
    String? cursor;
    bool changed = false;
    while (true) {
      final Result<ApiSessionChanges> answer = await _api.sessionChanges(
        since: since,
        cursor: cursor,
      );
      if (generation != _generation) return const Ok<bool>(false);
      switch (answer) {
        case Err<ApiSessionChanges>(:final AppFailure failure):
          return Err<bool>(failure);
        case Ok<ApiSessionChanges>(value: final ApiSessionChanges page):
          if (page.resyncRequired) {
            return _rebuild(page.serverTime, generation);
          }
          await _store.applyChanges(page.sessions, page.deletedIds);
          if (generation != _generation) return const Ok<bool>(false);
          changed |= page.sessions.isNotEmpty || page.deletedIds.isNotEmpty;
          cursor = page.nextCursor;
          if (cursor == null) {
            await _writeSince(page.serverTime);
            return Ok<bool>(changed);
          }
      }
    }
  }

  /// How many times a rebuild reads the whole listing before settling for a
  /// result it could not confirm.
  static const int _rebuildAttempts = 3;

  /// Replaces the catalog with what is live.
  ///
  /// [serverTime] came with the request that asked for the rebuild, so it is
  /// from before the listing began: anything that changes while the pages are
  /// being read is inside the next delta. Nothing is written until every page
  /// is in — a half-walked listing written with `replaceAll` would delete every
  /// session it hadn't reached.
  ///
  /// The listing pages by offset, so a session created or deleted mid-walk
  /// shifts the rows behind it and one can be read twice or not at all. The
  /// total the server reports is the check: when what was collected disagrees
  /// with it, the walk is run again. If it never agrees, the catalog is still
  /// replaced — what it holds is nearly right and better than stale — but no
  /// time is saved, so the next sync rebuilds again instead of trusting it.
  Future<Result<bool>> _rebuild(DateTime? serverTime, int generation) async {
    List<ApiSession> sessions = const <ApiSession>[];
    bool confirmed = false;
    for (int attempt = 0; attempt < _rebuildAttempts && !confirmed; attempt++) {
      switch (await _fetchAll()) {
        case Err<_Listing>(:final AppFailure failure):
          return Err<bool>(failure);
        case Ok<_Listing>(:final _Listing value):
          sessions = value.sessions;
          confirmed = value.confirmed;
      }
    }
    if (generation != _generation) return const Ok<bool>(false);
    await _store.replaceAll(sessions);
    if (generation != _generation) return const Ok<bool>(false);
    await _writeSince(confirmed ? serverTime : null);
    return const Ok<bool>(true);
  }

  Future<Result<_Listing>> _fetchAll() async {
    final List<ApiSession> collected = <ApiSession>[];
    int offset = 0;
    while (true) {
      final Result<ApiSessionPage> page = await _api.listSessions(
        offset: offset,
      );
      switch (page) {
        case Err<ApiSessionPage>(:final AppFailure failure):
          return Err<_Listing>(failure);
        case Ok<ApiSessionPage>(value: final ApiSessionPage value):
          collected.addAll(value.sessions);
          if (value.sessions.length < SessionsApi.pageSize) {
            final List<ApiSession> unique = _deduplicate(collected);
            final int? total = value.totalCount;
            return Ok<_Listing>(
              _Listing(
                unique,
                confirmed: total == null || total == unique.length,
              ),
            );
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

/// A full read of the listing, and whether it matched the server's own count.
@immutable
class _Listing {
  const _Listing(this.sessions, {required this.confirmed});

  final List<ApiSession> sessions;
  final bool confirmed;
}

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
