import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/location/location_providers.dart';
import 'track_filters.dart';
import 'track_listing.dart';

/// Everything stored locally, re-emitting on every catalog change.
final StreamProvider<List<StoredTrack>> storedTracksProvider =
    StreamProvider<List<StoredTrack>>((Ref ref) {
      return ref.watch(trackStoreProvider).watchTracks();
    }, name: 'storedTracks');

/// The current search, type filter and ordering.
class TrackFiltersController extends Notifier<TrackFilters> {
  static const String _sortKey = 'tracks.sort';

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  TrackFilters build() {
    // Only the sort preference persists. A search string or a type filter
    // restored from a previous session would look like a broken catalog.
    final String? storedSort = ref
        .watch(keyValueStoreProvider)
        .getString(_sortKey);
    return TrackFilters(
      sort: TrackSort.values.firstWhere(
        (TrackSort sort) => sort.name == storedSort,
        orElse: () => TrackSort.distance,
      ),
    );
  }

  void setQuery(String query) {
    if (query == state.query) return;
    state = state.copyWith(query: query);
  }

  Future<void> setSort(TrackSort sort) async {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    await _prefs.setString(_sortKey, sort.name);
  }

  void toggleType(TrackType type) => state = state.toggleType(type);

  void setCreator(TrackCreator creator) {
    if (creator == state.creator) return;
    state = state.copyWith(creator: creator);
  }

  void clear() {
    final TrackFilters cleared = state.cleared();
    if (cleared == state) return;
    state = cleared;
    // The sort went back to the default too, so persist that.
    unawaited(_prefs.setString(_sortKey, cleared.sort.name));
  }
}

final NotifierProvider<TrackFiltersController, TrackFilters>
trackFiltersProvider = NotifierProvider<TrackFiltersController, TrackFilters>(
  TrackFiltersController.new,
  name: 'trackFilters',
);

/// The list the screen renders.
///
/// Combines the stored catalog, the filters and the device position. A
/// position that is still resolving or unavailable is not an error — the list
/// simply orders alphabetically instead.
final Provider<AsyncValue<List<TrackListing>>> visibleTracksProvider =
    Provider<AsyncValue<List<TrackListing>>>((Ref ref) {
      final TrackFilters filters = ref.watch(trackFiltersProvider);
      final GeoPoint? origin = ref.watch(currentPositionProvider).valueOrNull;

      return ref
          .watch(storedTracksProvider)
          .whenData(
            (List<StoredTrack> tracks) => applyTrackFilters(
              tracks: tracks,
              filters: filters,
              origin: origin,
            ),
          );
    }, name: 'visibleTracks');

/// True when the distance sort is asked for but there is no position to
/// measure from, so the screen can explain why the order looks alphabetical.
final Provider<bool> distanceSortUnavailableProvider = Provider<bool>((
  Ref ref,
) {
  if (ref.watch(trackFiltersProvider).sort != TrackSort.distance) return false;
  return ref.watch(currentPositionProvider).valueOrNull == null;
}, name: 'distanceSortUnavailable');

/// One track with its configurations, for the detail screen.
final AutoDisposeFutureProviderFamily<StoredTrack?, String> trackByIdProvider =
    FutureProvider.autoDispose.family<StoredTrack?, String>((
      Ref ref,
      String id,
    ) async {
      // Re-resolves after a sync writes new data.
      ref.watch(storedTracksProvider);
      return ref.watch(trackStoreProvider).trackById(id);
    }, name: 'trackById');
