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
/// **Incremental, from the change feed.** `GET /sessions/changes` returns what
/// was created, changed or deleted since a cursor — deletions as tombstones,
/// re-scored sessions as changes — so a session removed or recalculated on
/// another device reaches this one without re-listing everything. A device
/// with no cursor walks the feed from the beginning, which both fills the
/// cache and yields the cursor; so does a weekly rebuild, which bounds how long
/// any drift between cache and server can survive.
///
/// **There is no summary backfill here.** Each session arrives with the brief a
/// row renders. The full analysis is one call per session, made when a driver
/// opens one. When a brief arrives stamped later than the cached analysis, the
/// store demotes the cached copy so that call is made again.
///
/// A Perseus without the change feed answers 404, and the sync falls back to
/// the full listing it always did.
class SessionSyncController extends Notifier<SessionSyncState> {
  static const String _lastSyncedKey = 'sessions.lastSyncedAt';
  static const String _cursorSinceKey = 'sessions.changeCursor.since';
  static const String _cursorAfterKey = 'sessions.changeCursor.afterId';
  static const String _lastFullKey = 'sessions.lastFullSyncAt';

  /// How often the cache is rebuilt from scratch even with a good cursor.
  static const Duration fullRebuildInterval = Duration(days: 7);

  bool _running = false;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  SessionStore get _store => ref.read(sessionStoreProvider);
  SessionsApi get _api => ref.read(sessionsApiProvider);
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionSyncState build() => const SessionSyncState();

  Future<void> sync({DateTime? now}) async {
    if (_running) return;
    _running = true;
    state = const SessionSyncState(isSyncing: true);
    final DateTime moment = now ?? DateTime.now().toUtc();
    try {
      final _Cursor? cursor = _readCursor();
      final DateTime? lastFull = DateTime.tryParse(
        _prefs.getString(_lastFullKey) ?? '',
      );
      final bool rebuild =
          cursor == null ||
          lastFull == null ||
          moment.difference(lastFull) >= fullRebuildInterval;

      final Result<bool> result = rebuild
          ? await _rebuild(moment)
          : await _catchUp(cursor);
      switch (result) {
        case Err<bool>(:final AppFailure failure):
          state = SessionSyncState(failure: failure);
        case Ok<bool>(value: final bool changed):
          await _prefs.setString(_lastSyncedKey, moment.toIso8601String());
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
    await sync(now: moment);
  }

  /// Applies every page after [cursor], saving the cursor after each one so an
  /// interrupted catch-up resumes where it stopped rather than from the start.
  Future<Result<bool>> _catchUp(_Cursor cursor) async {
    _Cursor at = cursor;
    bool changed = false;
    while (true) {
      final Result<ApiSessionChanges> page = await _api.sessionChanges(
        since: at.since,
        afterId: at.afterId,
      );
      switch (page) {
        case Err<ApiSessionChanges>(failure: final NotFoundFailure _):
          return _legacyRebuild();
        case Err<ApiSessionChanges>(:final AppFailure failure):
          return Err<bool>(failure);
        case Ok<ApiSessionChanges>(:final ApiSessionChanges value):
          await _store.applyChanges(value.sessions, value.deletedIds);
          changed |= value.sessions.isNotEmpty || value.deletedIds.isNotEmpty;
          at = _Cursor.after(value) ?? at;
          await _writeCursor(at);
          if (!value.hasMore) return Ok<bool>(changed);
      }
    }
  }

  /// Walks the feed from the beginning and replaces the cache with what is
  /// live. Nothing is written until the walk completes: a half-walked listing
  /// written with `replaceAll` would delete every session it hadn't reached.
  Future<Result<bool>> _rebuild(DateTime moment) async {
    final Map<String, ApiSession> live = <String, ApiSession>{};
    _Cursor? at;
    while (true) {
      final Result<ApiSessionChanges> page = await _api.sessionChanges(
        since: at?.since,
        afterId: at?.afterId,
      );
      switch (page) {
        case Err<ApiSessionChanges>(failure: final NotFoundFailure _):
          return _legacyRebuild();
        case Err<ApiSessionChanges>(:final AppFailure failure):
          return Err<bool>(failure);
        case Ok<ApiSessionChanges>(:final ApiSessionChanges value):
          for (final ApiSession session in value.sessions) {
            live[session.id] = session;
          }
          value.deletedIds.forEach(live.remove);
          at = _Cursor.after(value) ?? at;
          if (value.hasMore) continue;
      }
      break;
    }
    await _store.replaceAll(live.values.toList());
    if (at != null) await _writeCursor(at);
    await _prefs.setString(_lastFullKey, moment.toIso8601String());
    return const Ok<bool>(true);
  }

  /// The full listing, for a Perseus that predates the change feed. It gives
  /// no cursor, so the next sync tries the feed again.
  Future<Result<bool>> _legacyRebuild() async {
    switch (await _fetchAll()) {
      case Err<List<ApiSession>>(:final AppFailure failure):
        return Err<bool>(failure);
      case Ok<List<ApiSession>>(value: final List<ApiSession> sessions):
        await _store.replaceAll(sessions);
        await _clearCursor();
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
          // Partial results are discarded: a half-walked listing written with
          // `replaceAll` would delete every session the walk hadn't reached.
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

  _Cursor? _readCursor() {
    final DateTime? since = DateTime.tryParse(
      _prefs.getString(_cursorSinceKey) ?? '',
    );
    if (since == null) return null;
    final String? afterId = _prefs.getString(_cursorAfterKey);
    return _Cursor(since, afterId == null || afterId.isEmpty ? null : afterId);
  }

  Future<void> _writeCursor(_Cursor cursor) async {
    await _prefs.setString(
      _cursorSinceKey,
      cursor.since.toUtc().toIso8601String(),
    );
    await _prefs.setString(_cursorAfterKey, cursor.afterId ?? '');
  }

  Future<void> _clearCursor() async {
    await _prefs.remove(_cursorSinceKey);
    await _prefs.remove(_cursorAfterKey);
  }
}

/// Where the change feed resumes: past this moment, or past this session at
/// exactly this moment.
@immutable
class _Cursor {
  const _Cursor(this.since, this.afterId);

  final DateTime since;
  final String? afterId;

  static _Cursor? after(ApiSessionChanges page) => switch (page.nextSince) {
    final DateTime since => _Cursor(since, page.nextAfterId),
    null => null,
  };
}

final NotifierProvider<SessionSyncController, SessionSyncState>
sessionSyncControllerProvider =
    NotifierProvider<SessionSyncController, SessionSyncState>(
      SessionSyncController.new,
      name: 'sessionSync',
    );
