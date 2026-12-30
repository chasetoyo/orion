import '../api/models/api_track.dart';
import 'stored_track.dart';

/// The app's entire dependency on local persistence for tracks.
///
/// Same rule as auth, http, media and location: `package:drift` is importable
/// only under `services/database/drift/`. Features take this interface, so the
/// storage engine can be replaced — and so tests can run against an in-memory
/// implementation without a native SQLite build.
abstract interface class TrackStore {
  /// Merges a synced page into whatever is already stored.
  ///
  /// Implementations must be transactional and idempotent, and must replace
  /// each track's configurations wholesale rather than merging them — a layout
  /// deleted upstream has to disappear locally, and the API sends no tombstone
  /// for it.
  Future<void> upsertTracks(List<ApiTrackWithConfigs> tracks);

  /// Replaces the entire catalog atomically.
  ///
  /// Used by the first sync — see `TrackSyncController`. Must not leave the
  /// table empty partway through, or the list flickers into its empty state.
  Future<void> replaceAll(List<ApiTrackWithConfigs> tracks);

  /// Every stored track, re-emitting whenever the catalog changes.
  Stream<List<StoredTrack>> watchTracks();

  Future<List<StoredTrack>> allTracks();

  Future<StoredTrack?> trackById(String id);

  /// Used to tell a cold start from a warm one, and to notice that tracks have
  /// been removed upstream.
  Future<int> count();

  /// The id of every stored track.
  Future<Set<String>> trackIds();

  /// The newest `updated_at` held locally — the watermark for the next
  /// incremental sync. Null when nothing is stored.
  Future<DateTime?> latestUpdatedAt();

  /// Removes a track and its configurations.
  ///
  /// Deletion is applied here rather than left to the next sync because the
  /// list endpoint hard-filters `deleted = false` and so can never report one
  /// — `updated_after` only ever adds or changes rows.
  Future<void> deleteTrack(String id);

  /// [deleteTrack] for several at once, in one transaction.
  Future<void> deleteTracks(Set<String> ids);

  /// Removes one configuration, leaving its track alone.
  Future<void> deleteConfig(String configId);

  /// Removes the tracks and layouts only their owner can see, for sign-out.
  ///
  /// The official catalog is the same for every account, so it stays.
  Future<void> clearPrivate();
}
