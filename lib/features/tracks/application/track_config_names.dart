import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/stored_track.dart';
import '../../sharing/application/shared_layouts.dart';
import 'tracks_providers.dart';

/// The names a layout is known by.
typedef TrackConfigNames = ({String trackName, String configName});

/// Every layout in the local catalogue, indexed by config id.
///
/// The sessions query resolves these names in SQL by joining through
/// `track_configs` to `tracks`, but anything holding a bare config id — a
/// local recording, the lap timer's saved selection — has to do the same
/// lookup itself. Both used to walk the whole catalogue with a nested loop;
/// this builds the index once and shares it.
final Provider<Map<String, TrackConfigNames>> trackConfigNamesProvider =
    Provider<Map<String, TrackConfigNames>>((Ref ref) {
      final List<StoredTrack> tracks =
          ref.watch(storedTracksProvider).valueOrNull ?? const <StoredTrack>[];

      return <String, TrackConfigNames>{
        for (final StoredTrack track in tracks)
          for (final StoredTrackConfig config in track.configs)
            config.id: (trackName: track.name, configName: config.name),
      };
    }, name: 'trackConfigNames');

/// The same index, carrying the layouts themselves.
///
/// Anything that draws a `TrackLayoutMark` from a bare config id — a session
/// row, which stores `trackConfigId` and nothing else — needs the geometry,
/// not just the names. Kept beside [trackConfigNamesProvider] because it is
/// the same walk of the same catalogue, and separate from it because a row
/// that only wants a name shouldn't rebuild when a layout's geometry changes.
final Provider<Map<String, StoredTrackConfig>> trackConfigsByIdProvider =
    Provider<Map<String, StoredTrackConfig>>((Ref ref) {
      final List<StoredTrack> tracks =
          ref.watch(storedTracksProvider).valueOrNull ?? const <StoredTrack>[];

      return <String, StoredTrackConfig>{
        // Only found by a session driven there. The driver's own copy of a
        // layout wins, since it is the one that is kept up to date.
        ...ref.watch(sharedLayoutsProvider),
        for (final StoredTrack track in tracks)
          for (final StoredTrackConfig config in track.configs)
            config.id: config,
      };
    }, name: 'trackConfigsById');
