import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/api/devices_api.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';

@immutable
class DevicesState {
  const DevicesState({
    this.devices = const <ApiDevice>[],
    this.isLoading = false,
    this.hasLoaded = false,
    this.failure,
    this.removalFailure,
  });

  final List<ApiDevice> devices;
  final bool isLoading;

  /// Whether a load has ever completed.
  ///
  /// Separates "still fetching" from "fetched, and there are none", which the
  /// screen needs in order to choose between a blank body and the empty state.
  final bool hasLoaded;

  /// The last load failure. Never clears the list — a failed refresh leaves
  /// whatever was already on screen rather than blanking it.
  final AppFailure? failure;

  /// The last removal failure, shown inline until the next action.
  ///
  /// Kept apart from [failure] because they mean different things and can be
  /// true at once: the list may have loaded perfectly and a delete still be
  /// refused.
  final AppFailure? removalFailure;

  DevicesState copyWith({
    List<ApiDevice>? devices,
    bool? isLoading,
    bool? hasLoaded,
    AppFailure? failure,
    AppFailure? removalFailure,
    bool clearFailure = false,
    bool clearRemovalFailure = false,
  }) {
    return DevicesState(
      devices: devices ?? this.devices,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      failure: clearFailure ? null : (failure ?? this.failure),
      removalFailure: clearRemovalFailure
          ? null
          : (removalFailure ?? this.removalFailure),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DevicesState &&
          listEquals(other.devices, devices) &&
          other.isLoading == isLoading &&
          other.hasLoaded == hasLoaded &&
          other.failure == failure &&
          other.removalFailure == removalFailure;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(devices),
    isLoading,
    hasLoaded,
    failure,
    removalFailure,
  );
}

/// Owns the paired-device list.
///
/// Devices are not cached locally, unlike tracks and sessions. The list is
/// small, always server-owned, and useless offline — you cannot pair or unpair
/// without a network round trip either way — so a drift table would add a
/// migration and a stale-data problem to buy nothing.
class DevicesController extends AutoDisposeNotifier<DevicesState> {
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();
  bool _running = false;

  DevicesApi get _api => ref.read(devicesApiProvider);

  BluetoothService get _bluetooth => ref.read(bluetoothServiceProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  /// Mirrors the paired hardware into local storage so a session can find it
  /// at a track with no signal.
  ///
  /// Called on every change to the list rather than only on pairing, so a
  /// device removed on another phone stops being remembered here too.
  ///
  /// `firstOrNull` is unambiguous because Perseus permits one device of each
  /// type per account. It stays defensive rather than asserting: an older
  /// server, or a row that predates the rule, must not crash the list.
  Future<void> _rememberDevices(List<ApiDevice> devices) async {
    String? firstOf(ApiDeviceType type) => devices
        .where((ApiDevice d) => d.deviceType == type)
        .firstOrNull
        ?.hardwareId;

    final String? raceBoxId = firstOf(ApiDeviceType.raceBoxMini);
    // Read before the mirror is overwritten, so this still reflects what was
    // paired a moment ago rather than what `_rememberDevices` is about to
    // write.
    final String? previousRaceBoxId = ref.read(pairedRaceBoxProvider);

    await rememberPairedRaceBox(_prefs, raceBoxId);
    await rememberPairedObdAdapter(_prefs, firstOf(ApiDeviceType.veepeak));

    // The store is mutated in place, so nothing tells the providers that read
    // it to look again. Without this, pairing a device and then starting a
    // session in the same app run would record from whatever was paired when
    // those providers were first built.
    ref
      ..invalidate(pairedRaceBoxProvider)
      ..invalidate(pairedObdAdapterProvider)
      ..invalidate(telemetrySourceProvider);

    // A fresh pairing, not merely a list refresh confirming one that was
    // already there — a driver unpairing and repairing the same unit should
    // not silently flip them back from a phone they chose in between.
    if (raceBoxId != null && previousRaceBoxId == null) {
      await ref
          .read(gpsSourcePreferenceProvider.notifier)
          .set(GpsSourcePreference.raceBox);
    }
  }

  @override
  DevicesState build() => const DevicesState();

  /// Fetches the list. Overlapping calls are ignored rather than queued.
  Future<void> load() async {
    if (_running) return;
    _running = true;
    state = state.copyWith(isLoading: true, clearFailure: true);

    try {
      switch (await _api.listDevices()) {
        case Ok<List<ApiDevice>>(:final List<ApiDevice> value):
          await _rememberDevices(value);
          state = state.copyWith(
            devices: value,
            isLoading: false,
            hasLoaded: true,
            clearFailure: true,
          );
        case Err<List<ApiDevice>>(:final AppFailure failure):
          // The existing list stays. A driver in the paddock with no signal
          // should still see which devices they own.
          state = state.copyWith(isLoading: false, failure: failure);
      }
    } finally {
      _running = false;
    }
  }

  /// Pull-to-refresh's entry point. Same as [load], but throttled: a pull
  /// inside the cooldown still gives the gesture its usual feedback — it just
  /// never touches the network the user hit moments ago.
  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(moment)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    await load();
  }

  /// Unpairs [device], server first.
  ///
  /// The ordering is the whole point. The API call happens before anything
  /// local changes, and a failure leaves the row exactly where it was: a card
  /// that vanished from the list while the account still held the device would
  /// be a lie the user could only discover by reinstalling.
  ///
  /// Returns whether the OS-level bond was also cleared, which is false on iOS
  /// always — Core Bluetooth exposes no API for it — so the caller can point
  /// the user at system settings rather than claim the job is done.
  Future<DeviceRemoval> remove(ApiDevice device) async {
    state = state.copyWith(clearRemovalFailure: true);

    switch (await _api.deleteDevice(device.id)) {
      case Err<void>(:final AppFailure failure):
        state = state.copyWith(removalFailure: failure);
        return const DeviceRemoval.refused();

      case Ok<void>():
        // Only now is the device really gone, so only now do we drop the link
        // and the row.
        final bool bondCleared = await _bluetooth.forget(device.hardwareId);
        final List<ApiDevice> remaining = <ApiDevice>[
          for (final ApiDevice existing in state.devices)
            if (existing.id != device.id) existing,
        ];
        await _rememberDevices(remaining);
        state = state.copyWith(devices: remaining, clearRemovalFailure: true);
        return DeviceRemoval.removed(bondCleared: bondCleared);
    }
  }

  /// Adds a freshly paired device without a round trip.
  ///
  /// The pairing screen already holds the created device, so re-fetching just
  /// to show it would put a spinner between the driver and the card they just
  /// made.
  Future<void> addPaired(ApiDevice device) async {
    if (state.devices.any((ApiDevice existing) => existing.id == device.id)) {
      return;
    }
    final List<ApiDevice> next = <ApiDevice>[device, ...state.devices];
    await _rememberDevices(next);
    state = state.copyWith(devices: next, hasLoaded: true);
  }

  void clearRemovalFailure() {
    if (state.removalFailure == null) return;
    state = state.copyWith(clearRemovalFailure: true);
  }
}

/// What happened when a device was unpaired.
@immutable
class DeviceRemoval {
  const DeviceRemoval.removed({required this.bondCleared}) : didRemove = true;

  const DeviceRemoval.refused() : didRemove = false, bondCleared = false;

  final bool didRemove;

  /// Whether the OS-level Bluetooth bond was also cleared. Always false on
  /// iOS, and false on Android for a device this app has not connected to in
  /// this session, since a bond is keyed by the platform handle.
  final bool bondCleared;
}

final AutoDisposeNotifierProvider<DevicesController, DevicesState>
devicesControllerProvider =
    AutoDisposeNotifierProvider<DevicesController, DevicesState>(
      DevicesController.new,
      name: 'devicesController',
    );
