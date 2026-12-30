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
import '../../../services/telemetry/paired_gps_device.dart';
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

  /// A queued op the server refused outright.
  ///
  /// Distinct from [failure] and [removalFailure] because it reports on
  /// something the driver did minutes or days ago and has already been told
  /// succeeded. It survives until they acknowledge it.
  final AppFailure? queueFailure;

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
///   is queued; anything the server answers stops the change and tells the
///   driver, who is there to try again. A change already in the queue was
///   reported as done, so it stays there through a busy or failing server too,
///   and only an answer about the change itself takes it out.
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
  /// The app offers to pair one GPS device and one adapter. `firstOrNull` picks
  /// the newest where an account holds more anyway: Perseus only refuses a
  /// second of the same *type*, so two phones can add a RaceBox and a Dragy.
  /// Removing the one shown then brings up the other.
  Future<void> _rememberDevices(List<ApiDevice> devices) async {
    final ApiDevice? gps = devices
        .where((ApiDevice d) => d.deviceType.isGps)
        .firstOrNull;
    final ApiDevice? adapter = devices
        .where((ApiDevice d) => d.deviceType == ApiDeviceType.veepeak)
        .firstOrNull;
    // Read before the mirror is overwritten, so this still reflects what was
    // paired a moment ago rather than what is about to be written.
    final PairedGpsDevice? previousGps = ref.read(pairedGpsDeviceProvider);

    await rememberPairedGpsDevice(
      _prefs,
      gps == null
          ? null
          : PairedGpsDevice(
              hardwareId: gps.hardwareId,
              type: gps.deviceType,
              name: gps.deviceName,
            ),
    );
    await rememberPairedObdAdapter(_prefs, adapter?.hardwareId);

    // The store is mutated in place, so nothing tells the providers that read
    // it to look again. Without this, pairing a device and then starting a
    // session in the same app run would record from whatever was paired when
    // those providers were first built.
    ref
      ..invalidate(pairedGpsDeviceProvider)
      ..invalidate(pairedObdAdapterProvider)
      ..invalidate(telemetrySourceProvider);

    // A fresh pairing, not merely a list refresh confirming one that was
    // already there — a driver unpairing and repairing the same unit should
    // not silently flip them back from a phone they chose in between.
    if (gps != null && previousGps == null) {
      await ref
          .read(gpsSourcePreferenceProvider.notifier)
          .set(GpsSourcePreference.device);
    }
  }

  /// Opens on the cached list, synchronously.
  ///
  /// `hasLoaded` is true whenever anything was cached, because a list read
  /// from disk is an answer: the screen should show those cards, or the empty
  /// state, rather than the blank body it holds while a first fetch runs.
  @override
  DevicesState build() {
    final DeviceSnapshot cached = ref.watch(deviceCacheProvider).read();
    return DevicesState(
      devices: cached.devices,
      pending: cached.pending,
      hasLoaded: !cached.isEmpty,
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

  /// Writes a change everywhere it has to land: the mirror the lap timer
  /// reads, the cache the next launch opens on, and the state on screen.
  ///
  /// **Disk before state, and one write for both halves.** Every caller that
  /// changes the list and the queue together — an offline pairing, an offline
  /// unpair, a flushed op — passes both here, so a force-stop can land either
  /// side of the write but never inside it. What comes back on the next launch
  /// is a list and a queue that agree, which is the whole reason [DeviceCache]
  /// keeps them under one key.
  ///
  /// A null argument means that half is unchanged; passing `devices` is also
  /// what re-mirrors the paired hardware, so a list that did not move does not
  /// pay for it.
  Future<void> _apply({
    List<ApiDevice>? devices,
    List<PendingDeviceOp>? pending,
  }) async {
    final List<ApiDevice> nextDevices = devices ?? state.devices;
    final List<PendingDeviceOp> nextPending = pending ?? state.pending;

    if (devices != null) await _rememberDevices(nextDevices);
    await _cache.write(devices: nextDevices, pending: nextPending);
    state = state.copyWith(devices: nextDevices, pending: nextPending);
  }

  Future<void> _adopt(List<ApiDevice> devices) => _apply(devices: devices);

  Future<void> _dequeue(bool Function(PendingDeviceOp) matches) async {
    final List<PendingDeviceOp> next = _without(matches);
    if (next.length == state.pending.length) return;
    await _apply(pending: next);
  }

  List<PendingDeviceOp> _without(bool Function(PendingDeviceOp) matches) =>
      <PendingDeviceOp>[
        for (final PendingDeviceOp op in state.pending)
          if (!matches(op)) op,
      ];

  List<ApiDevice> _listWithout(String deviceId) => <ApiDevice>[
    for (final ApiDevice existing in state.devices)
      if (existing.id != deviceId) existing,
  ];

  /// Pull-to-refresh's entry point. Same as [load], but throttled: a pull
  /// inside the cooldown still gives the gesture its usual feedback — it just
  /// never touches the network the user hit moments ago.
  Future<void> refreshManually({DateTime? now}) async {
    final DateTime moment = now ?? DateTime.now().toUtc();
    if (!_manualRefreshThrottle.admit(
      moment,
      lastFailed: state.failure != null,
    )) {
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
  /// when the server does not answer at all. A refusal (a 500) still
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
        return DeviceRemoval.removed(
          bondCleared: await _applyRemoval(
            device,
            queueing: PendingDeviceOp.unpair(
              deviceId: device.id,
              queuedAt: DateTime.now().toUtc(),
            ),
          ),
        );

      case Err<void>(:final AppFailure failure):
        state = state.copyWith(removalFailure: failure);
        return const DeviceRemoval.refused();
    }
  }

  /// Drops the link and the row, whatever the server had to say about it.
  ///
  /// [queueing] is the delete Perseus has not been told about yet. It lands in
  /// the same write as the removal so the two can never disagree across a
  /// force-stop — a device that vanished from the list but left no queued
  /// delete would come back on the next fetch, since `GET /devices` reports no
  /// tombstones.
  Future<bool> _applyRemoval(
    ApiDevice device, {
    PendingDeviceOp? queueing,
  }) async {
    final bool bondCleared = await _bluetooth.forget(device.hardwareId);
    await _apply(
      devices: _listWithout(device.id),
      pending: queueing == null
          ? null
          : <PendingDeviceOp>[...state.pending, queueing],
    );
    state = state.copyWith(clearRemovalFailure: true);
    return bondCleared;
  }

  /// Registers a device the radio has already verified, and writes it down
  /// before anything else happens.
  ///
  /// This is the one place that decides what a pairing *means* when Perseus
  /// cannot be reached, and it lives here rather than in `PairingController`
  /// so that the moment a device is paired is the moment it is on disk. The
  /// pairing screen used to hand the device back up two navigator pops before
  /// anyone persisted it; a force-stop on the success screen lost a pairing
  /// that had genuinely happened, and offline there was no server row to
  /// recover it from.
  ///
  /// Only a *transport* failure gets a provisional id. A refusal is returned
  /// as an [Err] for the caller to show and to drop its link over — see the
  /// class doc.
  Future<Result<ApiDevice>> pairVerified({
    required ApiDeviceType deviceType,
    required String deviceName,
    required String hardwareId,
  }) async {
    final Result<ApiDevice> created = await _api.createDevice(
      CreateDeviceRequest(
        deviceType: deviceType,
        deviceName: deviceName,
        hardwareId: hardwareId,
      ),
    );

    switch (created) {
      case Ok<ApiDevice>(:final ApiDevice value):
        await addPaired(value);
        return Ok<ApiDevice>(value);

      case Err<ApiDevice>(:final AppFailure failure) when _isOffline(failure):
        // The device answered, so it is this driver's. Registration is
        // bookkeeping, and the queue carries it until there is a connection.
        final ApiDevice provisional = ApiDevice(
          id: newLocalDeviceId(),
          deviceType: deviceType,
          deviceName: deviceName,
          hardwareId: hardwareId,
          createdAt: DateTime.now().toUtc(),
        );
        debugPrint(
          'Orion: queueing ${deviceType.name} $hardwareId — '
          'Perseus unreachable: $failure',
        );
        await addPaired(provisional);
        return Ok<ApiDevice>(provisional);

      case Err<ApiDevice>(:final AppFailure failure):
        return Err<ApiDevice>(failure);
    }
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
    await _apply(
      devices: <ApiDevice>[device, ...state.devices],
      pending: isLocalDeviceId(device.id)
          ? <PendingDeviceOp>[
              ...state.pending,
              PendingDeviceOp.pair(
                device: device,
                queuedAt: DateTime.now().toUtc(),
              ),
            ]
          : null,
    );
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
        // Still no network, or a server in trouble. Stop rather than walking
        // the rest of the queue — every one of them is about to fail the same
        // way, and each costs a request or the connect timeout.
        if (!await _send(op)) break;
        cleared++;
      }
      return cleared;
    } finally {
      _flushing = false;
    }
  }

  /// Replays one op. Returns false when it has to wait for a later attempt,
  /// which is the caller's signal to stop and leave the rest queued.
  ///
  /// Whatever the answer, the row and the queue move together in a single
  /// write — an op dropped from the queue without the list catching up would
  /// be replayed or stranded on the next launch.
  Future<bool> _send(PendingDeviceOp op) async {
    final (AppFailure? failure, ApiDevice? registered) = switch (op.kind) {
      PendingDeviceOpKind.pair => await _sendPair(op),
      PendingDeviceOpKind.unpair => (await _sendUnpair(op), null),
    };

    if (failure != null && _mayPass(failure)) return false;

    final List<PendingDeviceOp> pending = _without(
      (PendingDeviceOp queued) => queued == op,
    );

    if (failure == null) {
      await _apply(
        // Perseus assigned the real id. Swap it in for the provisional one so
        // a later unpair has something the server recognises.
        devices: registered == null
            ? null
            : <ApiDevice>[
                for (final ApiDevice existing in state.devices)
                  if (existing.id == op.deviceId) registered else existing,
              ],
        pending: pending,
      );
      return true;
    }

    // The server answered, and the answer was no. The local row
    // goes, because keeping a card for a device the account does not hold is
    // the lie this controller exists to avoid.
    await _apply(
      devices: op.kind == PendingDeviceOpKind.pair
          ? _listWithout(op.deviceId)
          : null,
      pending: pending,
    );
    state = state.copyWith(queueFailure: failure);
    return true;
  }

  /// Replays a queued pairing, reporting the failure and the device Perseus
  /// created — the caller needs the second to retire the provisional id.
  Future<(AppFailure?, ApiDevice?)> _sendPair(PendingDeviceOp op) async {
    final CreateDeviceRequest? request = op.request;
    // A pair op that lost the fields it needs cannot be replayed and must not
    // sit in the queue forever. Dropping it leaves the local row, which the
    // next successful list either confirms or corrects.
    if (request == null) return (null, null);

    return switch (await _api.createDevice(request)) {
      Ok<ApiDevice>(:final ApiDevice value) => (null, value),
      Err<ApiDevice>(:final AppFailure failure) => (failure, null),
    };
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
      failure is ConnectionFailure ||
      // Nothing was sent: the sign-in token couldn't be fetched.
      failure is UnknownFailure;

  /// Whether a queued change that met [failure] is worth sending again.
  ///
  /// No connection, a busy or failing server, or a session that ended: none of
  /// them says anything about the device.
  static bool _mayPass(AppFailure failure) => switch (failure) {
    UnauthorizedFailure() => true,
    ServerFailure(:final int statusCode) =>
      statusCode >= 500 || statusCode == 408 || statusCode == 429,
    _ => _isOffline(failure),
  };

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
/// It holds a queue that outlives every screen by design — the flush
/// that matters most happens when a connection returns hours later, with the
/// driver looking at the lap timer — and `UploadScheduler` has to be able to
/// reach it without resurrecting it. Sign-out invalidates it explicitly.
final NotifierProvider<DevicesController, DevicesState>
devicesControllerProvider = NotifierProvider<DevicesController, DevicesState>(
  DevicesController.new,
  name: 'devicesController',
);
