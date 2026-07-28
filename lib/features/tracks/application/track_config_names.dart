import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/stored_track.dart';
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
