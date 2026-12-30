import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_providers.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/tracks_providers.dart';
import 'session_recorder.dart';
import 'track_bounds.dart';

/// The track and layout the lap timer will use, resolved from the local
/// catalogue.
@immutable
class SelectedTrack {
  const SelectedTrack({required this.track, required this.config});

  final StoredTrack track;
  final StoredTrackConfig config;

  /// The start/finish line, or null when this layout has none recorded.
  ///
  /// Without one there is nothing to time against. The seeded kart track is
  /// exactly this case: corner apexes and no line.
  GeoSegment? get startLine =>
      TrackGeometry.parseSegment(config.startLine ?? config.finishLine);

  bool get canTimeLaps => startLine != null;

  GeoBounds? get bounds =>
      trackBoundsFor(config: config, trackCentre: track.center);

  /// Everything the recorder needs, or null when this layout can't be timed.
  LapTimerSetup? get setup {
    final GeoSegment? line = startLine;
    if (line == null) return null;
    return LapTimerSetup(
      trackConfigId: config.id,
      startLine: line,
      bounds: bounds,
    );
  }
}

/// Remembers which layout the driver picked, across restarts.
///
/// Only the id is persisted; the track itself is resolved from the local
/// catalogue on read. Storing a copy would go stale the moment the catalogue
/// synced, and a lap timer pointed at a start line the server has since moved
/// is worse than one that has forgotten which track you chose.
class SelectedTrackController extends Notifier<String?> {
  static const String _storageKey = 'lapTimer.trackConfigId';

  @override
  String? build() => ref.watch(keyValueStoreProvider).getString(_storageKey);

  Future<void> select(String configId) async {
    if (configId == state) return;
    state = configId;
    await ref.read(keyValueStoreProvider).setString(_storageKey, configId);
  }

  /// Point the timer at a whole track, by its default layout.
  ///
  /// Drawing a track from the timer is a statement about where the driver is
  /// standing, so the timer follows it rather than asking them to pick the
  /// layout they just drew out of a list of one. The editor hands back a track
  /// id and the timer is chosen by layout, so the catalogue — already written
  /// by the save's sync — is what turns one into the other.
  Future<void> selectTrack(String trackId) async {
    final StoredTrack? track = await ref
        .read(trackStoreProvider)
        .trackById(trackId);
    final StoredTrackConfig? config = track?.defaultConfig;
    if (config == null) return;
    await select(config.id);
  }

  Future<void> clear() async {
    if (state == null) return;
    state = null;
    await ref.read(keyValueStoreProvider).remove(_storageKey);
  }
}

final NotifierProvider<SelectedTrackController, String?>
selectedTrackConfigIdProvider =
    NotifierProvider<SelectedTrackController, String?>(
      SelectedTrackController.new,
      name: 'selectedTrackConfigId',
    );

/// The chosen layout, resolved against the local track catalogue.
///
/// Null when nothing has been picked, or when what was picked is no longer in
/// the catalogue — a layout deleted upstream, or a device that hasn't synced
/// tracks yet. Both read the same way to the screen: choose a track.
final Provider<AsyncValue<SelectedTrack?>> selectedTrackProvider =
    Provider<AsyncValue<SelectedTrack?>>((Ref ref) {
      final String? configId = ref.watch(selectedTrackConfigIdProvider);
      if (configId == null) {
        return const AsyncData<SelectedTrack?>(null);
      }

      return ref.watch(storedTracksProvider).whenData((
        List<StoredTrack> tracks,
      ) {
        for (final StoredTrack track in tracks) {
          for (final StoredTrackConfig config in track.configs) {
            if (config.id == configId) {
              return SelectedTrack(track: track, config: config);
            }
          }
        }
        return null;
      });
    }, name: 'selectedTrack');

/// One layout by its id, for a screen that was only handed the id. Null until
/// the catalogue has been read, or when the layout is gone from it.
final AutoDisposeProviderFamily<StoredTrackConfig?, String>
trackConfigByIdProvider = Provider.autoDispose
    .family<StoredTrackConfig?, String>((Ref ref, String configId) {
      for (final StoredTrack track
          in ref.watch(storedTracksProvider).valueOrNull ??
              const <StoredTrack>[]) {
        for (final StoredTrackConfig config in track.configs) {
          if (config.id == configId) return config;
        }
      }
      return null;
    }, name: 'trackConfigById');
