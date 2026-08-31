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
import 'device_cache.dart';
import 'pending_device_op.dart';

@immutable
class DevicesState {
  const DevicesState({
    this.devices = const <ApiDevice>[],
    this.pending = const <PendingDeviceOp>[],
    this.isLoading = false,
    this.hasLoaded = false,
    this.failure,
    this.removalFailure,
    this.queueFailure,
  });

  final List<ApiDevice> devices;

  /// Pairings and unpairings this phone has applied but not yet sent.
  ///
  /// Drives the "waiting to sync" mark on a card. Kept in the state rather
  /// than read from [DeviceCache] at paint time so a flush that empties the
  /// queue repaints the rows that were marked.
  final List<PendingDeviceOp> pending;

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

  /// A queued op the server refused outright — almost always a 409 on a
  /// pairing made offline, because the hardware was claimed in the meantime.
  ///
  /// Distinct from [failure] and [removalFailure] because it reports on
  /// something the driver did minutes or days ago and has already been told
  /// succeeded. It survives until they acknowledge it.
  final AppFailure? queueFailure;

  /// Whether [device] is still waiting to reach Perseus.
  bool isPending(ApiDevice device) =>
      pending.any((PendingDeviceOp op) => op.deviceId == device.id);

  DevicesState copyWith({
    List<ApiDevice>? devices,
    List<PendingDeviceOp>? pending,
    bool? isLoading,
    bool? hasLoaded,
    AppFailure? failure,
    AppFailure? removalFailure,
    AppFailure? queueFailure,
    bool clearFailure = false,
    bool clearRemovalFailure = false,
    bool clearQueueFailure = false,
  }) {
    return DevicesState(
      devices: devices ?? this.devices,
      pending: pending ?? this.pending,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      failure: clearFailure ? null : (failure ?? this.failure),
      removalFailure: clearRemovalFailure
          ? null
          : (removalFailure ?? this.removalFailure),
      queueFailure: clearQueueFailure
          ? null
          : (queueFailure ?? this.queueFailure),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DevicesState &&
          listEquals(other.devices, devices) &&
          listEquals(other.pending, pending) &&
          other.isLoading == isLoading &&
          other.hasLoaded == hasLoaded &&
          other.failure == failure &&
          other.removalFailure == removalFailure &&
          other.queueFailure == queueFailure;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(devices),
    Object.hashAll(pending),
    isLoading,
    hasLoaded,
    failure,
    removalFailure,
    queueFailure,
  );
}

/// Owns the paired-device list, and the changes to it this phone still owes
/// Perseus.
///
/// This list used to be the one server-owned collection with no local copy,
/// on the reasoning that pairing needed a round trip anyway. Both halves of
/// that were wrong. Pairing is a radio operation — it works with the radios on
/// and the network off — and the place a driver most needs to add a device is
/// the place with no signal. So the server call became bookkeeping that can
/// wait, and this controller is where the waiting is kept.
///
/// Three rules hold the design together:
///
/// * **The server still decides, when it can answer.** Every change is tried
///   against Perseus first. Only a *transport* failure — offline, timed out —
///   is queued; a 409 or a 500 is the server saying no, and that still stops
///   the change and tells the driver. Queueing a refusal would be inventing an
///   answer nobody gave.
/// * **A local pair that never shipped is cancelled, not deleted.** Unpairing
///   a device whose `POST` is still queued drops the queued pair and stops.
///   There is no row on the server to delete, and its id is one this phone
///   minted — see [isLocalDeviceId].
/// * **The displayed list is the cached one.** [DeviceCache] holds the list
///   already projected — a queued pair is in it, a queued unpair is out of it
///   — so a cold launch with no signal paints the right thing without
///   replaying a queue first, and a later fetch cannot resurrect a device the
///   driver removed while offline. That matters because `GET /devices` reports
///   no tombstones: to a fetch, a queued deletion looks exactly like a device
///   that is still there.
class DevicesController extends Notifier<DevicesState> {
  final ManualRefreshThrottle _manualRefreshThrottle = ManualRefreshThrottle();
  bool _running = false;
  bool _flushing = false;

  DevicesApi get _api => ref.read(devicesApiProvider);

  BluetoothService get _bluetooth => ref.read(bluetoothServiceProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  DeviceCache get _cache => ref.read(deviceCacheProvider);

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

  /// Opens on the cached list, synchronously.
  ///
  /// `hasLoaded` is true whenever anything was cached, because a list read
  /// from disk is an answer: the screen should show those cards, or the empty
  /// state, rather than the blank body it holds while a first fetch runs.
  @override
  DevicesState build() {
    final DeviceCache cache = ref.watch(deviceCacheProvider);
    final List<ApiDevice> cached = cache.readDevices();
    final List<PendingDeviceOp> pending = cache.readPending();
    return DevicesState(
      devices: cached,
      pending: pending,
      hasLoaded: cached.isNotEmpty || pending.isNotEmpty,
    );
  }

  /// Fetches the list. Overlapping calls are ignored rather than queued.
  ///
  /// Flushes the queue first, so what comes back already reflects the changes
  /// this phone made offline and the projection below has less to correct.
  Future<void> load() async {
    if (_running) return;
    _running = true;
    state = state.copyWith(isLoading: true, clearFailure: true);

    try {
      await _flush();

      switch (await _api.listDevices()) {
        case Ok<List<ApiDevice>>(:final List<ApiDevice> value):
          await _adopt(_project(value));
          state = state.copyWith(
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

  /// Folds what this phone still owes over what the server just said.
  ///
  /// The server cannot know about a pairing that hasn't been sent, and its
  /// list endpoint hard-filters deleted rows rather than reporting them — so
  /// an unpair still in the queue comes back looking like a live device. Both
  /// are corrected here rather than being allowed to flicker on screen.
  List<ApiDevice> _project(List<ApiDevice> fromServer) {
    final Set<String> removed = <String>{
      for (final PendingDeviceOp op in state.pending)
        if (op.kind == PendingDeviceOpKind.unpair) op.deviceId,
    };
    final List<ApiDevice> queuedPairs = <ApiDevice>[
      for (final PendingDeviceOp op in state.pending)
        if (op.kind == PendingDeviceOpKind.pair) _deviceFor(op),
    ];
    // A queued pair the server already knows about — the POST landed but its
    // response didn't — is matched by hardware id, not by our provisional one.
    final Set<String> serverHardware = <String>{
      for (final ApiDevice device in fromServer) device.hardwareId,
    };

    return <ApiDevice>[
      for (final ApiDevice device in fromServer)
        if (!removed.contains(device.id)) device,
      for (final ApiDevice device in queuedPairs)
        if (!serverHardware.contains(device.hardwareId)) device,
    ];
  }

  static ApiDevice _deviceFor(PendingDeviceOp op) => ApiDevice(
    id: op.deviceId,
    deviceType: op.deviceType ?? ApiDeviceType.unknown,
    deviceName: op.deviceName ?? '',
    hardwareId: op.hardwareId ?? '',
    createdAt: op.queuedAt,
  );

  /// Writes a new list everywhere it has to land: the mirror the lap timer
  /// reads, the cache the next launch opens on, and the state on screen.
  Future<void> _adopt(List<ApiDevice> devices) async {
    await _rememberDevices(devices);
    await _cache.writeDevices(devices);
    state = state.copyWith(devices: devices);
  }

  Future<void> _queue(PendingDeviceOp op) async {
    final List<PendingDeviceOp> next = <PendingDeviceOp>[...state.pending, op];
    await _cache.writePending(next);
    state = state.copyWith(pending: next);
  }

  Future<void> _dequeue(bool Function(PendingDeviceOp) matches) async {
    final List<PendingDeviceOp> next = <PendingDeviceOp>[
      for (final PendingDeviceOp op in state.pending)
        if (!matches(op)) op,
    ];
    if (next.length == state.pending.length) return;
    await _cache.writePending(next);
    state = state.copyWith(pending: next);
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

  /// Unpairs [device].
  ///
  /// Server first, and the ordering is still the point: a card that vanished
  /// while the account genuinely still held the device would be a lie the
  /// driver could only discover by reinstalling. What changed is what happens
  /// when the server does not answer at all. A refusal (a 409, a 500) still
  /// leaves the row exactly where it was and reports itself; a dead network
  /// queues the delete and removes the device here, because being in a paddock
  /// is not the server saying no.
  ///
  /// A device whose pairing has not shipped yet never reaches the network:
  /// there is nothing to delete, so the queued pair is simply cancelled.
  ///
  /// Returns whether the OS-level bond was also cleared, which is false on iOS
  /// always — Core Bluetooth exposes no API for it — so the caller can point
  /// the user at system settings rather than claim the job is done.
  Future<DeviceRemoval> remove(ApiDevice device) async {
    state = state.copyWith(clearRemovalFailure: true);

    if (isLocalDeviceId(device.id)) {
      await _dequeue((PendingDeviceOp op) => op.deviceId == device.id);
      return DeviceRemoval.removed(bondCleared: await _applyRemoval(device));
    }

    switch (await _api.deleteDevice(device.id)) {
      // Already gone server-side — someone unpaired it on another phone. The
      // outcome the driver asked for, so it is not worth an error.
      case Ok<void>() || Err<void>(failure: NotFoundFailure()):
        return DeviceRemoval.removed(bondCleared: await _applyRemoval(device));

      case Err<void>(:final AppFailure failure) when _isOffline(failure):
        await _queue(
          PendingDeviceOp.unpair(
            deviceId: device.id,
            queuedAt: DateTime.now().toUtc(),
          ),
        );
        return DeviceRemoval.removed(bondCleared: await _applyRemoval(device));

      case Err<void>(:final AppFailure failure):
        state = state.copyWith(removalFailure: failure);
        return const DeviceRemoval.refused();
    }
  }

  /// Drops the link and the row, whatever the server had to say about it.
  Future<bool> _applyRemoval(ApiDevice device) async {
    final bool bondCleared = await _bluetooth.forget(device.hardwareId);
    await _adopt(<ApiDevice>[
      for (final ApiDevice existing in state.devices)
        if (existing.id != device.id) existing,
    ]);
    state = state.copyWith(clearRemovalFailure: true);
    return bondCleared;
  }

  /// Adds a freshly paired device without a round trip.
  ///
  /// The pairing screen already holds the created device, so re-fetching just
  /// to show it would put a spinner between the driver and the card they just
  /// made.
  ///
  /// A device carrying a provisional id was paired over the radio while
  /// Perseus was unreachable, so it arrives with its registration still owed —
  /// the id says so, and nothing has to thread a flag through two navigation
  /// layers to repeat it.
  Future<void> addPaired(ApiDevice device) async {
    if (state.devices.any((ApiDevice existing) => existing.id == device.id)) {
      return;
    }
    if (isLocalDeviceId(device.id)) {
      await _queue(
        PendingDeviceOp.pair(device: device, queuedAt: DateTime.now().toUtc()),
      );
    }
    await _adopt(<ApiDevice>[device, ...state.devices]);
    state = state.copyWith(hasLoaded: true);
  }

  /// Sends everything the queue is holding, oldest first.
  ///
  /// Called by [load] and by `UploadScheduler` on the same triggers that
  /// retry a recording: an app resume, a connection coming back, a launch.
  /// Returns how many ops it managed to clear.
  Future<int> flushPending() => _flush();

  Future<int> _flush() async {
    if (_flushing || state.pending.isEmpty) return 0;
    _flushing = true;
    try {
      int cleared = 0;
      // A copy, because each op mutates the queue as it settles.
      for (final PendingDeviceOp op in <PendingDeviceOp>[...state.pending]) {
        // Still no network. Stop rather than walking the rest of the queue —
        // every one of them is about to fail the same way, and each costs the
        // connect timeout.
        if (!await _send(op)) break;
        cleared++;
      }
      return cleared;
    } finally {
      _flushing = false;
    }
  }

  /// Replays one op. Returns false when the network is the problem, which is
  /// the caller's signal to stop and leave the rest queued.
  Future<bool> _send(PendingDeviceOp op) async {
    final AppFailure? failure = switch (op.kind) {
      PendingDeviceOpKind.pair => await _sendPair(op),
      PendingDeviceOpKind.unpair => await _sendUnpair(op),
    };

    if (failure != null && _isOffline(failure)) return false;

    await _dequeue((PendingDeviceOp queued) => queued == op);
    if (failure == null) return true;

    // The server answered, and the answer was no. Almost always a 409 on a
    // pairing made offline: the hardware was claimed by another account, or
    // this one took a second device of the type in between. The local row
    // goes, because keeping a card for a device the account does not hold is
    // the lie this controller exists to avoid.
    if (op.kind == PendingDeviceOpKind.pair) {
      await _adopt(<ApiDevice>[
        for (final ApiDevice existing in state.devices)
          if (existing.id != op.deviceId) existing,
      ]);
    }
    state = state.copyWith(queueFailure: failure);
    return true;
  }

  Future<AppFailure?> _sendPair(PendingDeviceOp op) async {
    final CreateDeviceRequest? request = op.request;
    // A pair op that lost the fields it needs cannot be replayed and must not
    // sit in the queue forever. Dropping it leaves the local row, which the
    // next successful list either confirms or corrects.
    if (request == null) return null;

    switch (await _api.createDevice(request)) {
      case Ok<ApiDevice>(:final ApiDevice value):
        // Perseus assigned the real id. Swap it in for the provisional one so
        // a later unpair has something the server recognises.
        await _adopt(<ApiDevice>[
          for (final ApiDevice existing in state.devices)
            if (existing.id == op.deviceId) value else existing,
        ]);
        return null;
      case Err<ApiDevice>(:final AppFailure failure):
        return failure;
    }
  }

  Future<AppFailure?> _sendUnpair(PendingDeviceOp op) async {
    return switch (await _api.deleteDevice(op.deviceId)) {
      // Already gone is the outcome we wanted.
      Ok<void>() || Err<void>(failure: NotFoundFailure()) => null,
      Err<void>(:final AppFailure failure) => failure,
    };
  }

  /// Whether [failure] means "no network" rather than "no".
  ///
  /// The same distinction `AuthTokenProviderAdapter` draws before it signs
  /// anyone out, and for the same reason: being offline is not an answer.
  static bool _isOffline(AppFailure failure) =>
      failure is NetworkFailure || failure is TimeoutFailure;

  void clearQueueFailure() {
    if (state.queueFailure == null) return;
    state = state.copyWith(clearQueueFailure: true);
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

/// Deliberately not `autoDispose`.
///
/// It was, when the list was screen-scoped and re-fetched on every open. Now
/// it holds a queue that outlives the Devices screen by design — the flush
/// that matters most happens when a connection returns hours later, with the
/// driver looking at the lap timer — and `UploadScheduler` has to be able to
/// reach it without resurrecting it. Sign-out invalidates it explicitly.
final NotifierProvider<DevicesController, DevicesState>
devicesControllerProvider = NotifierProvider<DevicesController, DevicesState>(
  DevicesController.new,
  name: 'devicesController',
);
