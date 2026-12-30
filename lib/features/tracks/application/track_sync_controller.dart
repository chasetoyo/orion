import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/tracks_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/track_store.dart';

@immutable
class TrackSyncState {
  const TrackSyncState({this.isSyncing = false, this.failure});

  final bool isSyncing;

  /// The last sync failure, if any. Never blocks the list — stored tracks are
  /// still shown; this only drives a quiet notice.
  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackSyncState &&
          other.isSyncing == isSyncing &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(isSyncing, failure);
}

/// Keeps the local track catalog current.
///
/// The catalog is downloaded whole once, on a new install or after signing in.
/// From then on a sync asks only for what changed. That can never report a
/// removed track, so each answer also carries how many tracks there are, and
/// [_reconcile] sorts out a difference from the ids alone.
///
/// Runs when the Tracks tab first builds, not during `bootstrap`: the track
/// endpoints are authenticated and at bootstrap there is no token yet — the
/// auth gate has not even decided whether anyone is signed in.
class TrackSyncController extends Notifier<TrackSyncState> {
  static const String _lastSyncedKey = 'tracks.lastSyncedAt';

  /// Named for the catalog it dates. Phones that last synced under the old
  /// `tracks.lastFullSyncAt` still hold kart-only tracks, and finding nothing
  /// here makes their next sync the full rebuild that clears them.
  static const String _lastFullSyncKey = 'tracks.noKartOnly.lastFullSyncAt';

  /// The most missing tracks one sync fetches. Nothing should ever be missing,
  /// so this only stops a surprise from becoming hundreds of requests. The next
  /// sync carries on.
  static const int _maxMissingFetches = 20;

  bool _running = false;

  /// Moves when sign-out invalidates this, so a sync already waiting on the
  /// network can tell that its answer belongs to an account that has left.
  int _generation = 0;
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();

  TrackStore get _store => ref.read(trackStoreProvider);

  TracksApi get _api => ref.read(tracksApiProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  TrackSyncState build() {
    ref.onDispose(() {
      _generation++;
      _running = false;
    });
    return const TrackSyncState();
  }

  /// Brings the catalog up to date. Safe to call repeatedly; overlapping calls
  /// are ignored rather than queued.
  Future<void> sync({DateTime? now}) async {
    if (_running) return;
    _running = true;
    final int generation = _generation;
    state = const TrackSyncState(isSyncing: true);

    final DateTime moment = now ?? DateTime.now().toUtc();
    try {
      final bool wantsFull = await _needsFullSync();
      final Result<ApiTrackPage> fetched = await _fetchAll(
        updatedAfter: wantsFull ? null : await _store.latestUpdatedAt(),
      );

      if (generation != _generation) return;

      switch (fetched) {
        case Err<ApiTrackPage>(:final AppFailure failure):
          state = TrackSyncState(failure: failure);
          return;

        case Ok<ApiTrackPage>(:final ApiTrackPage value):
          if (wantsFull) {
            await _store.replaceAll(value.tracks);
            if (generation != _generation) return;
            await _prefs.setString(_lastFullSyncKey, moment.toIso8601String());
          } else if (value.tracks.isNotEmpty) {
            // An empty incremental response means nothing changed; writing
            // anything at all would churn the stream for no reason.
            await _store.upsertTracks(value.tracks);
          }
          if (generation != _generation) return;
          if (value.catalogCount case final int count) {
            await _reconcile(count, generation);
            if (generation != _generation) return;
          }
          await _prefs.setString(_lastSyncedKey, moment.toIso8601String());
          if (generation != _generation) return;
          state = const TrackSyncState();
      }
    } finally {
      if (generation == _generation) _running = false;
    }
  }

  /// Pull-to-refresh's entry point. Same as [sync], but throttled: a pull
  /// inside the cooldown still gives the gesture its usual feedback — it just
  /// never touches the network the user hit moments ago.
  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(
      moment,
      lastFailed: state.failure != null,
    )) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await sync(now: moment);
  }

  Future<bool> _needsFullSync() async {
    if (await _store.count() == 0) return true;
    return _prefs.getString(_lastFullSyncKey) == null;
  }

  /// Drops the tracks the server no longer lists, when the count says some are
  /// gone, and fetches any this phone never got.
  ///
  /// One pass and no retry. If a request fails, the counts still differ on the
  /// next sync, which tries again. Nothing is deleted without a complete list.
  Future<void> _reconcile(int catalogCount, int generation) async {
    // Read before asking, so a track the driver saves while the request is out
    // is not taken for one the server has dropped.
    final Set<String> held = await _store.trackIds();
    if (held.length == catalogCount) return;

    final Result<Set<String>> listed = await _api.trackIds();
    if (generation != _generation) return;
    if (listed is! Ok<Set<String>>) return;

    final Set<String> gone = held.difference(listed.value);
    if (gone.isNotEmpty) await _store.deleteTracks(gone);

    final List<ApiTrackWithConfigs> missing = <ApiTrackWithConfigs>[];
    for (final String id
        in listed.value.difference(held).take(_maxMissingFetches)) {
      final Result<ApiTrackWithConfigs> track = await _api.track(id);
      if (generation != _generation) return;
      if (track case Ok<ApiTrackWithConfigs>(
        :final ApiTrackWithConfigs value,
      )) {
        missing.add(value);
      }
    }
    if (missing.isNotEmpty) await _store.upsertTracks(missing);
  }

  /// Walks the paginated endpoint to the end.
  ///
  /// The last page is the one that comes back short.
  Future<Result<ApiTrackPage>> _fetchAll({DateTime? updatedAfter}) async {
    final List<ApiTrackWithConfigs> collected = <ApiTrackWithConfigs>[];
    int offset = 0;

    while (true) {
      final Result<ApiTrackPage> page = await _api.listTracks(
        updatedAfter: updatedAfter,
        offset: offset,
      );

      switch (page) {
        case Err<ApiTrackPage>():
          // Partial results are discarded: half a catalog written over a full
          // one is worse than a stale but complete one.
          return page;

        case Ok<ApiTrackPage>(:final ApiTrackPage value):
          // A Perseus from before `exclude_kart_only` ignores it and sends
          // them anyway. One that counts has the filter, and dropping a track
          // it counted would leave the two numbers apart for good.
          collected.addAll(
            value.tracks.where(
              (ApiTrackWithConfigs e) =>
                  value.catalogCount != null || !e.track.isKartOnly,
            ),
          );
          if (value.tracks.length < TracksApi.pageSize) {
            return Ok<ApiTrackPage>(
              ApiTrackPage(
                tracks: _deduplicate(collected),
                catalogCount: value.catalogCount,
              ),
            );
          }
          offset += TracksApi.pageSize;
      }
    }
  }

  /// Offset pagination over a list the server orders by name can return the
  /// same track on two pages if rows are inserted between requests. Later wins.
  static List<ApiTrackWithConfigs> _deduplicate(
    List<ApiTrackWithConfigs> tracks,
  ) {
    final Map<String, ApiTrackWithConfigs> byId =
        <String, ApiTrackWithConfigs>{};
    for (final ApiTrackWithConfigs entry in tracks) {
      byId[entry.track.id] = entry;
    }
    return byId.values.toList();
  }
}

final NotifierProvider<TrackSyncController, TrackSyncState>
trackSyncControllerProvider =
    NotifierProvider<TrackSyncController, TrackSyncState>(
      TrackSyncController.new,
      name: 'trackSync',
    );
