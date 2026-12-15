import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/tracks_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/database/track_store.dart';
import '../../lap_timer/application/selected_track_controller.dart';

/// Deleting a track, or one of its layouts.
///
/// Server first, then the local row — the same order as unpairing a device,
/// and for the same reason: a row that vanished locally while the account
/// still held it would come back on the next sync, which reads as the delete
/// having silently failed.
///
/// No state beyond the last failure. The list is driven by the store, so a
/// successful delete removes the row without anything here saying so.
class TrackRemovalController extends AutoDisposeNotifier<AppFailure?> {
  TracksApi get _api => ref.read(tracksApiProvider);

  TrackStore get _store => ref.read(trackStoreProvider);

  @override
  AppFailure? build() => null;

  /// Returns whether the track is gone.
  Future<bool> removeTrack(String trackId) async {
    state = null;

    switch (await _api.deleteTrack(trackId)) {
      case Err<void>(:final AppFailure failure):
        state = failure;
        return false;
      case Ok<void>():
        // Read before the delete: afterwards there is no track to ask which
        // layouts it had.
        final StoredTrack? track = await _store.trackById(trackId);
        await _store.deleteTrack(trackId);
        if (track != null) {
          final String? selected = ref.read(selectedTrackConfigIdProvider);
          final bool selectedWasHere = track.configs.any(
            (StoredTrackConfig c) => c.id == selected,
          );
          if (selectedWasHere) {
            await ref.read(selectedTrackConfigIdProvider.notifier).clear();
          }
        }
        return true;
    }
  }

  /// Returns whether the layout is gone.
  Future<bool> removeConfig(String trackId, String configId) async {
    state = null;

    switch (await _api.deleteTrackConfig(trackId, configId)) {
      case Err<void>(:final AppFailure failure):
        state = failure;
        return false;
      case Ok<void>():
        await _store.deleteConfig(configId);
        if (ref.read(selectedTrackConfigIdProvider) == configId) {
          await ref.read(selectedTrackConfigIdProvider.notifier).clear();
        }
        return true;
    }
  }

  void clearFailure() {
    if (state != null) state = null;
  }
}

final AutoDisposeNotifierProvider<TrackRemovalController, AppFailure?>
trackRemovalControllerProvider =
    AutoDisposeNotifierProvider<TrackRemovalController, AppFailure?>(
      TrackRemovalController.new,
      name: 'trackRemoval',
    );
