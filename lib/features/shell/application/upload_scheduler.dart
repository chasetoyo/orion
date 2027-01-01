import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/connectivity/connectivity_providers.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../devices/application/devices_controller.dart';
import '../../lap_timer/application/recording_upload_controller.dart';
import '../../sessions/application/session_sync_controller.dart';

/// Decides *when* recorded sessions try to upload.
///
/// [RecordingUploadController] stays the mechanism — it knows how to send a
/// recording and what to do when that fails. This owns the schedule, and the
/// split is what keeps either half comprehensible.
///
/// Before this existed the app made exactly one upload attempt per launch: the
/// post-frame callback in `LapTimerScreen.initState`. That reads like a
/// per-tab trigger, but `HomeShell` keeps all three tabs alive in an
/// `IndexedStack`, so it fires once when the shell mounts and never again.
/// Finish a session with no signal and nothing retried until the app was
/// restarted.
///
/// Lives in `features/shell` because it coordinates two features — uploads and
/// session sync — and the shell is already where cross-tab coordination lives
/// (`shellTabProvider` is here for the same reason).
class UploadScheduler extends AutoDisposeNotifier<void>
    with WidgetsBindingObserver {
  late final ManualRefreshThrottle _throttle = ManualRefreshThrottle(
    cooldown: ref.read(uploadCooldownProvider),
  );

  final ManualRefreshThrottle _pullThrottle = ManualRefreshThrottle();

  StreamSubscription<bool>? _connectivity;

  /// The next attempt nobody has to ask for.
  ///
  /// The other triggers all need something to happen. A weak signal that never
  /// drops, or one that returns inside the cooldown, is none of them, and the
  /// session would wait until the app was next opened.
  Timer? _retry;
  int _retries = 0;
  bool _disposed = false;

  @override
  void build() {
    final WidgetsBinding binding = WidgetsBinding.instance..addObserver(this);

    // Only the false → true edge is worth acting on. The service never emits
    // an initial value, so subscribing does not itself trigger an upload.
    _connectivity = ref
        .read(connectivityServiceProvider)
        .onOnlineChanged()
        .listen((bool online) {
          if (online) unawaited(_attempt());
        });

    ref.onDispose(() {
      _disposed = true;
      _retry?.cancel();
      binding.removeObserver(this);
      unawaited(_connectivity?.cancel());
    });

    // Catch up on anything a previous run left behind: a recording the app
    // died in the middle of, and whatever is already queued.
    unawaited(_catchUp());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The common case this exists for: the phone was in a pocket on the drive
    // home and found a network somewhere along the way.
    if (state == AppLifecycleState.resumed) unawaited(_attempt());
  }

  /// A user asked directly — a retry, or a session they just finished. Skips
  /// the cooldown, because waiting would look broken.
  Future<void> uploadNow() => _attempt(userInitiated: true);

  /// The upload half of a pull-to-refresh. Spaced like the refresh itself, or
  /// every pull would send a waiting session's megabytes again.
  Future<void> uploadOnPull() async {
    if (_pullThrottle.admit(DateTime.now())) await uploadNow();
  }

  Future<void> _catchUp() async {
    await ref
        .read(recordingUploadControllerProvider.notifier)
        .recoverInterrupted();
    await _attempt(userInitiated: true);
  }

  /// One entry point for every trigger.
  ///
  /// [userInitiated] bypasses the cooldown. Automatic triggers go through it
  /// so a flapping connection can't re-send a multi-megabyte body every few
  /// seconds; `admit` measures from the last *admitted* call, so repeated
  /// denials can't push the next real attempt further out.
  Future<void> _attempt({bool userInitiated = false}) async {
    // Signed out, there is no bearer token and every request would 401.
    // `HomeShell` lingers inside AuthGate's switcher for a beat after sign-out,
    // which is exactly when a resume or connectivity edge could land.
    if (ref.read(currentUserProvider) == null) return;

    // Devices before the throttle, deliberately. The queue holds at most a
    // couple of small JSON calls, so the cooldown below — sized for a backfill
    // body carrying every sample of a session — is the wrong yardstick for it.
    // A pairing made in a paddock is also the thing a driver is most likely to
    // be waiting on, and making it sit out a minute behind an upload it has
    // nothing to do with would be the wrong trade.
    await ref.read(devicesControllerProvider.notifier).flushPending();
    if (_disposed) return;
    if (!ref.read(devicesControllerProvider).hasLoaded) {
      unawaited(_restoreDevices());
    }

    // Always consult the throttle, even when the answer can't stop us: a
    // user-initiated attempt still marks the clock, so an automatic trigger
    // arriving seconds later spaces itself from the upload that just ran
    // rather than treating it as never having happened.
    final bool admitted = _throttle.admit(DateTime.now());
    if (!userInitiated && !admitted) {
      await _retryIfWaiting(soon: true);
      return;
    }

    // The run in flight takes whatever is queued behind it, and syncs after.
    if (!ref.read(recordingUploadControllerProvider)) {
      await ref
          .read(recordingUploadControllerProvider.notifier)
          .uploadPending();
      if (_disposed) return;
      await _syncUploaded();
    }
    await _retryIfWaiting();
  }

  /// Fetches the paired devices a sign-out cleared from the phone, which would
  /// otherwise stay missing until a device screen was opened.
  Future<void> _restoreDevices() async {
    await ref.read(devicesControllerProvider.notifier).load();
    // The adapter's own sweep ran before there was one to reach. A controller
    // nothing has opened yet makes its own.
    if (_disposed || !ref.exists(deviceConnectionControllerProvider)) return;
    await ref
        .read(deviceConnectionControllerProvider.notifier)
        .reconnectRemembered();
  }

  /// Brings down what the server has accepted, then drops the local copies.
  ///
  /// Asks the store rather than this attempt's count, so a session whose sync
  /// failed last time is finished off too. The upload controller deliberately
  /// doesn't do this itself, which would make lap_timer depend on sessions.
  Future<void> _syncUploaded() async {
    final Set<String> uploaded = await _idsIn(RecordingUploadState.uploaded);
    if (uploaded.isEmpty || _disposed) return;

    await ref.read(sessionSyncControllerProvider.notifier).syncFresh();
    if (_disposed) return;

    // Only once the real session is on this device is the local copy
    // redundant. A failed sync leaves the recordings marked `uploaded`, and
    // the next successful one reaps them.
    if (ref.read(sessionSyncControllerProvider).failure != null) return;
    await ref
        .read(recordingUploadControllerProvider.notifier)
        .reapUploaded(only: uploaded);
  }

  /// Sets the next attempt if anything is still on its way, waiting longer
  /// each time: every failed upload can cost megabytes.
  ///
  /// [soon] starts the waits over, for a trigger the cooldown turned away: a
  /// network that has just returned shouldn't sit out a wait of minutes.
  Future<void> _retryIfWaiting({bool soon = false}) async {
    if (_disposed) return;
    final bool recordingsWaiting =
        (await _idsIn(RecordingUploadState.pending)).isNotEmpty ||
        (await _idsIn(RecordingUploadState.uploaded)).isNotEmpty;
    if (_disposed) return;
    final bool waiting =
        recordingsWaiting ||
        ref.read(devicesControllerProvider).pending.isNotEmpty;
    if (!waiting) {
      _retry?.cancel();
      _retries = 0;
      return;
    }
    if (soon && _retries > 0) {
      _retry?.cancel();
      _retries = 0;
    }
    // A later trigger must not push back an attempt already on its way.
    if (_retry?.isActive ?? false) return;
    final Duration delay =
        ref.read(uploadRetryDelayProvider) * (1 << _retries.clamp(0, 3));
    _retry = Timer(delay, () {
      _retries++;
      unawaited(_attempt());
    });
  }

  Future<Set<String>> _idsIn(RecordingUploadState state) async => <String>{
    for (final RecordedSession recording
        in await ref.read(recordingStoreProvider).watchRecordings().first)
      if (recording.uploadState == state) recording.id,
  };
}

/// The first wait before an upload is tried again by itself. It doubles with
/// each attempt, up to eight times this.
final Provider<Duration> uploadRetryDelayProvider = Provider<Duration>(
  (Ref ref) => const Duration(seconds: 65),
  name: 'uploadRetryDelay',
);

/// How long an automatic upload attempt waits after the last one.
///
/// Longer than the sync throttle's 20s: a backfill body carries every sample
/// of a session, so a wasted attempt costs megabytes rather than a small JSON
/// list. A provider rather than a constant so tests can collapse it instead of
/// waiting out a real minute.
final Provider<Duration> uploadCooldownProvider = Provider<Duration>(
  (Ref ref) => const Duration(seconds: 60),
  name: 'uploadCooldown',
);

final AutoDisposeNotifierProvider<UploadScheduler, void>
uploadSchedulerProvider = AutoDisposeNotifierProvider<UploadScheduler, void>(
  UploadScheduler.new,
  name: 'uploadScheduler',
);
