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
/// Runs when the Tracks tab first builds, not during `bootstrap`: the track
/// endpoints are authenticated and at bootstrap there is no token yet — the
/// auth gate has not even decided whether anyone is signed in.
class TrackSyncController extends Notifier<TrackSyncState> {
  static const String _lastSyncedKey = 'tracks.lastSyncedAt';

  /// Named for the catalog it dates. Phones that last synced under the old
  /// `tracks.lastFullSyncAt` still hold kart-only tracks, and finding nothing
  /// here makes their next sync the full rebuild that clears them.
  static const String _lastFullSyncKey = 'tracks.noKartOnly.lastFullSyncAt';

  /// How often to rebuild the catalog from scratch.
  ///
  /// This exists because **the API never reports deletions**: its list query
  /// hard-filters `deleted = false`, so `updated_after` can only ever add or
  /// change rows. Without a periodic rebuild, a track withdrawn upstream would
  /// sit on the device forever. Drop this once Perseus sends tombstones.
  static const Duration fullResyncInterval = Duration(days: 7);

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
      final bool wantsFull = await _needsFullSync(moment);
      final Result<List<ApiTrackWithConfigs>> fetched = await _fetchAll(
        updatedAfter: wantsFull ? null : await _store.latestUpdatedAt(),
      );

      if (generation != _generation) return;

      switch (fetched) {
        case Err<List<ApiTrackWithConfigs>>(:final AppFailure failure):
          state = TrackSyncState(failure: failure);
          return;

        case Ok<List<ApiTrackWithConfigs>>(
          :final List<ApiTrackWithConfigs> value,
        ):
          if (wantsFull) {
            await _store.replaceAll(value);
            if (generation != _generation) return;
            await _prefs.setString(_lastFullSyncKey, moment.toIso8601String());
          } else if (value.isNotEmpty) {
            // An empty incremental response means nothing changed; writing
            // anything at all would churn the stream for no reason.
            await _store.upsertTracks(value);
          }
          if (generation != _generation) return;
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
    if (!_manualRefreshThrottle.admit(moment)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await sync(now: moment);
  }

  Future<bool> _needsFullSync(DateTime now) async {
    if (await _store.count() == 0) return true;

    final DateTime? lastFull = _parse(_prefs.getString(_lastFullSyncKey));
    if (lastFull == null) return true;
    return now.difference(lastFull) >= fullResyncInterval;
  }

  /// Walks the paginated endpoint to the end.
  ///
  /// There is no total count in the response, so the only way to know the last
  /// page is that it came back short. At 295 tracks this is three requests.
  Future<Result<List<ApiTrackWithConfigs>>> _fetchAll({
    DateTime? updatedAfter,
  }) async {
    final List<ApiTrackWithConfigs> collected = <ApiTrackWithConfigs>[];
    int offset = 0;

    while (true) {
      final Result<List<ApiTrackWithConfigs>> page = await _api.listTracks(
        updatedAfter: updatedAfter,
        offset: offset,
      );

      switch (page) {
        case Err<List<ApiTrackWithConfigs>>(:final AppFailure failure):
          // Partial results are discarded: half a catalog written over a full
          // one is worse than a stale but complete one.
          return Err<List<ApiTrackWithConfigs>>(failure);

        case Ok<List<ApiTrackWithConfigs>>(
          :final List<ApiTrackWithConfigs> value,
        ):
          // A Perseus from before `exclude_kart_only` ignores it and sends
          // them anyway. The page is still measured by what was sent.
          collected.addAll(
            value.where((ApiTrackWithConfigs e) => !e.track.isKartOnly),
          );
          if (value.length < TracksApi.pageSize) {
            return Ok<List<ApiTrackWithConfigs>>(_deduplicate(collected));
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

  static DateTime? _parse(String? raw) =>
      raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}

final NotifierProvider<TrackSyncController, TrackSyncState>
trackSyncControllerProvider =
    NotifierProvider<TrackSyncController, TrackSyncState>(
      TrackSyncController.new,
      name: 'trackSync',
    );
