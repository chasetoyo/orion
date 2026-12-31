import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/paired_gps_device.dart';
import 'manual_disconnects.dart';

/// What the last attempt to reach one device did.
///
/// Deliberately *not* a link state. Whether a device is connected is owned by
/// [deviceLinkStatesProvider], which reads it from the radio; this is only the
/// story of the attempt, and the two must never both claim to answer "is it
/// connected".
@immutable
class DeviceConnectAttempt {
  const DeviceConnectAttempt({this.inProgress = false, this.failure});

  final bool inProgress;

  /// Why the last attempt failed, or null when it succeeded or never ran.
  ///
  /// Recorded for automatic attempts too, but **the timer never renders
  /// it.** Opening the app across town from the car is not an error, and a
  /// driver who did not ask for a connection should not be handed a failure
  /// about one. The device's own screen shows only what the phone got in the way
  /// of; a device that did not answer just reads as not connected.
  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceConnectAttempt &&
          other.inProgress == inProgress &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(inProgress, failure);
}

/// Reconnects paired hardware, on launch and on demand.
///
/// Before this existed a link was only ever opened by pairing or by starting a
/// session, so every card read "Not connected" until a driver committed to a
/// recording. The status was accurate and useless: the one moment you want to
/// know whether the RaceBox on the dash is awake is *before* the green flag,
/// not after.
///
/// The launch sweep is quiet by design. It reads which devices are paired from
/// [KeyValueStore] rather than from Perseus — the same mirror a session uses,
/// for the same reason, since a driver opening the app in the paddock has no
/// signal and the devices endpoint would simply fail. Nothing it does surfaces
/// an error.
class DeviceConnectionController
    extends AutoDisposeNotifier<Map<String, DeviceConnectAttempt>> {
  bool _sweeping = false;
  bool _disposed = false;

  /// How long to wait before each try at reopening an adapter that dropped.
  /// It stops after the last: a car switched off is not coming back soon.
  static const List<Duration> reopenDelays = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
  ];

  Timer? _reopen;

  BluetoothService get _bluetooth => ref.read(bluetoothServiceProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  ManualDisconnects get _held => ref.read(manualDisconnectsProvider.notifier);

  @override
  Map<String, DeviceConnectAttempt> build() {
    ref
      ..onDispose(() {
        _disposed = true;
        _reopen?.cancel();
      })
      ..listen<AsyncValue<Map<String, DeviceLinkState>>>(
        deviceLinkStatesProvider,
        _onLinks,
      );

    // A microtask, not a direct call: [connect] writes state before its first
    // await, and writing state during `build` is an error in Riverpod. The
    // sweep is also long — a scan window is twelve seconds per device — and
    // nothing should wait on it.
    unawaited(Future<void>.microtask(reconnectRemembered));

    return const <String, DeviceConnectAttempt>{};
  }

  /// Attempts every remembered device once, reporting nothing.
  ///
  /// Sequential rather than concurrent. The platform scan is a process-wide
  /// singleton, so two discoveries in flight cancel each other; the service
  /// serialises them anyway, and doing it here as well keeps the state legible
  /// — one device says "Connecting", not both at once for half a minute.
  Future<void> reconnectRemembered() async {
    if (_sweeping) return;
    _sweeping = true;
    try {
      final Map<String, ApiDeviceType> pairings = rememberedPairings();
      if (pairings.isEmpty) return;
      // A background sweep must never itself prompt for permission or nag
      // about a radio that's off — that's what the pairing flow is for. It
      // simply has nothing useful to attempt this run.
      if (!(await _bluetooth.availability()).isReady) return;
      for (final MapEntry<String, ApiDeviceType> pairing in pairings.entries) {
        if (_disposed) return;
        // Read per device rather than once up front: a sweep is twelve seconds
        // of scanning apiece, which is long enough for a driver to disconnect
        // something while it is running.
        if (ref.read(manualDisconnectsProvider).contains(pairing.key)) continue;
        await connect(pairing.key, pairing.value);
      }
    } finally {
      _sweeping = false;
    }
  }

  /// Starts reopening the adapter when its link goes from up to gone, so it is
  /// back before the driver presses Start.
  ///
  /// The GPS device is left out: a session reopens it, and a RaceBox is often
  /// switched off by hand between sessions.
  void _onLinks(
    AsyncValue<Map<String, DeviceLinkState>>? before,
    AsyncValue<Map<String, DeviceLinkState>> now,
  ) {
    final String? adapter = _prefs.getString(pairedObdAdapterKey);
    if (adapter == null || adapter.isEmpty) return;
    if (before?.valueOrNull?[adapter] != DeviceLinkState.connected) return;
    if (now.valueOrNull?[adapter] != null) return;
    _scheduleReopen(adapter, 0);
  }

  void _scheduleReopen(String adapter, int attempt) {
    _reopen?.cancel();
    if (attempt >= reopenDelays.length) {
      debugPrint('Orion: gave up reopening $adapter');
      return;
    }
    _reopen = Timer(reopenDelays[attempt], () async {
      // Any of these can change during the wait.
      if (_prefs.getString(pairedObdAdapterKey) != adapter ||
          ref.read(manualDisconnectsProvider).contains(adapter) ||
          _bluetooth.currentLinkStates[adapter] == DeviceLinkState.connected) {
        return;
      }
      debugPrint('Orion: reopening $adapter, try ${attempt + 1}');
      final bool isBack = await connect(adapter, ApiDeviceType.veepeak);
      if (!isBack && !_disposed) _scheduleReopen(adapter, attempt + 1);
    });
  }

  /// Opens a link to one device, and records why if it will not open.
  ///
  /// Returns whether the device answered, so a screen can decide what to do
  /// next without reaching back into state.
  Future<bool> connect(String hardwareId, ApiDeviceType type) async {
    if (state[hardwareId]?.inProgress ?? false) return false;
    // Asking for a link is the plainest retraction there is of "leave it
    // alone". Safe to do unconditionally: the only caller that is not a
    // driver's own tap is [reconnectRemembered], which skips held devices
    // before it gets here.
    _held.release(hardwareId);
    _write(hardwareId, const DeviceConnectAttempt(inProgress: true));

    final Result<void> result = await _bluetooth.connect(hardwareId, type);
    if (_disposed) return result is Ok<void>;

    switch (result) {
      case Ok<void>():
        _write(hardwareId, const DeviceConnectAttempt());
        return true;
      case Err<void>(:final AppFailure failure):
        _write(hardwareId, DeviceConnectAttempt(failure: failure));
        return false;
    }
  }

  /// Drops the link to [hardwareId], if this app holds one, and **keeps it
  /// dropped** — see [ManualDisconnects] for what was reconnecting it a
  /// heartbeat later.
  ///
  /// Leaves the remembered attempt state alone: a driver choosing to
  /// disconnect is not the same fact as the last attempt having failed.
  Future<void> disconnect(String hardwareId) async {
    // Recorded before the link goes, not after. Dropping it is what wakes the
    // sweep and the timer's GPS preview, and either of them reading this a
    // moment too late would reconnect the device the driver just let go.
    _held.hold(hardwareId);
    await _bluetooth.disconnect(hardwareId);
  }

  /// Forgets what we know about [hardwareId], for a device that has just been
  /// unpaired. A stale "couldn't find it" outliving the device it described
  /// would reappear against the next device to reuse the identifier — and so
  /// would a standing instruction not to connect to it.
  void forget(String hardwareId) {
    _held.release(hardwareId);
    if (!state.containsKey(hardwareId)) return;
    state = <String, DeviceConnectAttempt>{...state}..remove(hardwareId);
  }

  /// Which hardware this account has paired, from the local mirror.
  ///
  /// One GPS device and one adapter. Reading the mirror rather
  /// than the endpoint is what lets this run at a track.
  @visibleForTesting
  Map<String, ApiDeviceType> rememberedPairings() {
    final Map<String, ApiDeviceType> pairings = <String, ApiDeviceType>{};

    void add(String? hardwareId, ApiDeviceType type) {
      if (hardwareId == null || hardwareId.isEmpty) return;
      pairings[hardwareId] = type;
    }

    final PairedGpsDevice? gps = readPairedGpsDevice(_prefs);
    if (gps != null) add(gps.hardwareId, gps.type);
    add(_prefs.getString(pairedObdAdapterKey), ApiDeviceType.veepeak);
    return pairings;
  }

  void _write(String hardwareId, DeviceConnectAttempt attempt) {
    if (_disposed) return;
    state = <String, DeviceConnectAttempt>{...state, hardwareId: attempt};
  }
}

final AutoDisposeNotifierProvider<
  DeviceConnectionController,
  Map<String, DeviceConnectAttempt>
>
deviceConnectionControllerProvider =
    AutoDisposeNotifierProvider<
      DeviceConnectionController,
      Map<String, DeviceConnectAttempt>
    >(DeviceConnectionController.new, name: 'deviceConnectionController');
