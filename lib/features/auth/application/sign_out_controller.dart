import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/theme/color_safe_controller.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../services/analytics/usage_sharing_controller.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/paired_gps_device.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../devices/application/devices_controller.dart';
import '../../devices/application/manual_disconnects.dart';
import '../../lap_timer/application/selected_track_controller.dart';
import '../../lap_timer/application/session_recorder.dart';
import '../../sessions/application/playback_channels_controller.dart';
import '../../sessions/application/playback_view_controller.dart';
import '../../sessions/application/session_sync_controller.dart';
import '../../sessions/application/sessions_providers.dart';
import '../../settings/application/end_when_parked_controller.dart';
import '../../settings/application/units_controller.dart';
import '../../shell/shell_tab.dart';
import '../../tracks/application/track_sync_controller.dart';
import '../../tracks/application/tracks_providers.dart';

/// Signing out, and everything that has to leave with the session.
///
/// Sign-out used to be one call to `AuthService.signOut`, which ended the
/// session and nothing else: the next account to sign in on the handset opened
/// onto the previous driver's tracks, their sessions, their paired hardware and
/// their selected layout. None of that is ours to keep once the account it
/// describes is gone, so this ends the session *and* takes the account's data
/// on this device with it.
///
/// Three things deliberately survive:
///
/// * **Recordings that have not uploaded.** A recorded session is the only copy
///   of a drive that happened — nothing re-fetches it — and the sign-out sheet
///   promises it stays. Signing back in resumes the upload where it stopped.
///   The open end of that promise: a recording carries no account of its own,
///   so a *different* account signing in on the same phone would upload it.
///   Deleting a drive to close that hole is the worse trade; stamping the
///   recording with the account that made it is the right fix when it comes.
/// * **The official tracks**, which are the same for every account.
/// * **Theme, colors, units, ending when parked, usage sharing and the replay's map view.** They
///   describe the phone in the cradle, not the account that was signed into it. Everything else in [KeyValueStore] goes.
class SignOutController extends Notifier<bool> {
  /// The preferences a sign-out leaves behind. Everything else is account
  /// data, including keys added after this was written — see
  /// [KeyValueStore.keys].
  static const Set<String> keptPreferences = <String>{
    ThemeModeController.storageKey,
    UnitsController.storageKey,
    ColorSafeController.storageKey,
    EndWhenParkedController.storageKey,
    UsageSharingController.storageKey,
    PlaybackViewController.onMapKey,
    PlaybackViewController.followingKey,
    PlaybackTabController.storageKey,
  };

  /// Whether a sign-out is running. Every entry point reads it to refuse a
  /// second press: the tree is about to be swapped underneath the row that was
  /// tapped, which is exactly when a double tap is easiest.
  @override
  bool build() => false;

  /// Ends the session and clears what belonged to it.
  ///
  /// Deliberately **not** autoDispose, and deliberately not reliant on the
  /// caller staying mounted: signing out tears down the whole signed-in tree,
  /// so the widget that started this is gone long before the clearing below
  /// finishes.
  ///
  /// The auth call goes first. If it fails there is still a session, and
  /// wiping the device under a driver who is still signed in would be the
  /// worse of the two outcomes; the failure comes back for the caller to
  /// describe.
  Future<VoidResult> signOut() async {
    if (state) return const Ok<void>(null);
    state = true;
    try {
      // Ends a running session before its account goes away — `stop()` closes
      // the recording and keeps it, so this never costs a drive. A no-op when
      // nothing is recording.
      await _quietly(ref.read(sessionRecorderProvider.notifier).stop);
      await _quietly(_closeDeviceLinks);

      final VoidResult result = await ref.read(authServiceProvider).signOut();
      if (result case Err<void>()) return result;

      await _clearAccountData();
      return const Ok<void>(null);
    } finally {
      state = false;
    }
  }

  /// Deletes the account, then signs out of what is left of it.
  ///
  /// Perseus deletes the data and the sign-in together, so a failure leaves
  /// both in place and nothing on the phone has been touched.
  Future<VoidResult> deleteAccount() async {
    final AccountApi api = ref.read(accountApiProvider);
    final Result<ApiUser> user = await api.currentUser();
    if (user case Err<ApiUser>(:final AppFailure failure)) {
      // Not there any more: an earlier try worked, and its answer got lost.
      if (failure is! NotFoundFailure) return Err<void>(failure);
    } else if (user case Ok<ApiUser>(:final ApiUser value)) {
      final VoidResult deleted = await api.deleteAccount(value.id);
      if (deleted case Err<void>()) return deleted;
    }
    return signOut();
  }

  /// Clears what belonged to the account after a session that ended without
  /// [signOut]: its session was rejected.
  ///
  /// Skipped while a drive is recording. Nobody asked for that one to end, and
  /// the leftover cache costs less than the rest of the drive.
  Future<void> clearAfterLostSession() async {
    if (state || ref.read(sessionRecorderProvider).phase.holdsReceivers) return;
    state = true;
    try {
      await _quietly(_closeDeviceLinks);
      await _clearAccountData();
    } finally {
      state = false;
    }
  }

  /// Drops the radio links to the account's hardware.
  ///
  /// The reconnect sweep dies with the signed-in tree, but an open GATT
  /// connection does not — it would sit there draining a RaceBox on behalf of
  /// an account that is no longer signed in. The paired ids are read first so
  /// an account with no hardware never wakes the radio at all.
  Future<void> _closeDeviceLinks() async {
    final List<String> paired = <String>[
      ?ref.read(pairedGpsDeviceProvider)?.hardwareId,
      ?ref.read(pairedObdAdapterProvider),
    ];
    if (paired.isEmpty) return;

    final BluetoothService bluetooth = ref.read(bluetoothServiceProvider);
    for (final String hardwareId in paired) {
      await bluetooth.disconnect(hardwareId);
    }
  }

  Future<void> _clearAccountData() async {
    // Before anything is cleared, so a sync still waiting on the network
    // cannot save the old account's rows, or its sync times, afterwards.
    ref
      ..invalidate(trackSyncControllerProvider)
      ..invalidate(sessionSyncControllerProvider);

    // The caches first: they are the visible half — a track list and a session
    // list belonging to someone else. The official catalog stays, but its sync
    // times go with the preferences below: only a full sync finds the next
    // account's own tracks, which can be older than anything stored here.
    await _quietly(ref.read(trackStoreProvider).clearPrivate);
    await _quietly(ref.read(sessionStoreProvider).clear);

    final KeyValueStore prefs = ref.read(keyValueStoreProvider);
    for (final String key in prefs.keys()) {
      if (keptPreferences.contains(key)) continue;
      await _quietly(() => prefs.remove(key));
    }

    await _quietly(ref.read(profilePhotoStoreProvider).clear);

    _invalidateAccountState();
  }

  /// Runs one step of the clearing, and refuses to let it stop the rest.
  ///
  /// The session is already gone by the time any of this runs, so there is
  /// nothing left to report to and nothing the driver could retry. A photo
  /// that would not delete must not be the reason the previous account's
  /// sessions are still on the phone.
  Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step();
    } catch (error) {
      debugPrint('Orion: sign-out could not finish a step: $error');
    }
  }

  /// Rebuilds everything that read the preferences just deleted.
  ///
  /// [KeyValueStore] is mutated in place and tells nobody, so a provider that
  /// read a key during `build` is holding the old value until something
  /// invalidates it — the same reason pairing a device has to invalidate
  /// [pairedGpsDeviceProvider]. The stored-track and stored-session streams are
  /// absent on purpose: those are drift queries, and clearing the tables
  /// pushes an empty list on its own.
  void _invalidateAccountState() {
    ref.read(gpsSourcePreferenceProvider.notifier).endSession();
    ref
      ..invalidate(shellTabProvider)
      ..invalidate(selectedTrackConfigIdProvider)
      ..invalidate(trackFiltersProvider)
      ..invalidate(sessionFiltersProvider)
      ..invalidate(manualDisconnectsProvider)
      // Not autoDispose any more, and it holds the previous account's device
      // list and their unsent pairings. The keys behind both are already gone
      // with the rest of the store; this drops what is still in memory.
      ..invalidate(devicesControllerProvider)
      ..invalidate(pairedGpsDeviceProvider)
      ..invalidate(pairedObdAdapterProvider)
      ..invalidate(obdChannelsProvider)
      ..invalidate(playbackChannelIdsProvider)
      ..invalidate(playbackMapChannelProvider)
      ..invalidate(sessionRecorderProvider);
  }
}

final NotifierProvider<SignOutController, bool> signOutControllerProvider =
    NotifierProvider<SignOutController, bool>(
      SignOutController.new,
      name: 'signOut',
    );
