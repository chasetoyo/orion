import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/session_store.dart';
import '../../lap_timer/application/recording_upload_controller.dart';
import 'session_listing.dart';
import 'session_sync_controller.dart';

/// Deletes a session, whichever half of the list it came from.
///
/// The list mixes two things that look alike and are not: rows Perseus owns,
/// and recordings still sitting on this device waiting for signal. Deleting
/// them means different work — one is a request, the other is a local file —
/// and getting that backwards would either leave a row the account still holds
/// or throw away a drive that exists nowhere else.
///
/// No state of its own beyond the last failure: the list is driven by the
/// store's stream, so a successful delete removes the row without anything
/// here having to say so.
class SessionRemovalController extends AutoDisposeNotifier<AppFailure?> {
  SessionsApi get _api => ref.read(sessionsApiProvider);

  SessionStore get _store => ref.read(sessionStoreProvider);

  @override
  AppFailure? build() => null;

  /// Returns whether the session is gone.
  Future<bool> remove(SessionListing listing) async {
    state = null;

    switch (listing) {
      case PendingSessionListing():
        // Never uploaded, so there is nothing to ask the server about. The
        // recording controller already owns discarding, including the samples
        // on disk.
        await ref
            .read(recordingUploadControllerProvider.notifier)
            .discard(listing.recording.id);
        return true;

      case SyncedSessionListing():
        // Server first, exactly as unpairing a device is. A row that vanished
        // locally while the account still held the session would come back on
        // the next sync, which reads as the delete having silently failed.
        switch (await _api.deleteSession(listing.session.id)) {
          case Err<void>(:final AppFailure failure):
            state = failure;
            return false;
          case Ok<void>():
            await _store.deleteSession(listing.session.id);
            // Perseus has already recomputed the progress inside the
            // delete, but the views that fetch it live only refetch when
            // this moves. Without it this device is the one that keeps showing
            // the deleted drive's best until some later sync happens to change
            // something.
            ref.read(sessionDataVersionProvider.notifier).state++;
            // The flag has passed to another session, which only a sync can
            // name. Not awaited: the delete itself is already done.
            if (listing.isPersonalBest) {
              unawaited(
                ref.read(sessionSyncControllerProvider.notifier).sync(),
              );
            }
            return true;
        }
    }
  }

  void clearFailure() {
    if (state != null) state = null;
  }
}

final AutoDisposeNotifierProvider<SessionRemovalController, AppFailure?>
sessionRemovalControllerProvider =
    AutoDisposeNotifierProvider<SessionRemovalController, AppFailure?>(
      SessionRemovalController.new,
      name: 'sessionRemoval',
    );
