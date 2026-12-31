import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/analytics/analytics.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/discovered_device.dart';
import 'devices_controller.dart';

/// Where the pairing flow currently stands.
///
/// There is no state here for "the radio is unavailable". Whether Bluetooth
/// can be used is settled by `ensureBluetoothReady` before this screen is ever
/// pushed, so a controller that also modelled it would give the screen a
/// second, later answer to a question already asked.
enum PairingStage { scanning, idle, connecting, registering, paired }

@immutable
class PairingState {
  const PairingState({
    this.stage = PairingStage.scanning,
    this.found = const <DiscoveredDevice>[],
    this.connectingTo,
    this.failure,
    this.paired,
    this.showAll = false,
  });

  final PairingStage stage;

  /// Candidates so far, strongest signal first, so the device in the driver's
  /// hand floats to the top of the list.
  final List<DiscoveredDevice> found;

  final DiscoveredDevice? connectingTo;
  final AppFailure? failure;

  /// Whether the list holds every device nearby, not only the names this
  /// family is known by.
  final bool showAll;

  /// Set once the device is paired *and on disk*, and the screen's cue to pop.
  ///
  /// Not "once Perseus accepted it": offline it carries the provisional id
  /// [DevicesController] minted, and the registration is queued behind it.
  final ApiDevice? paired;

  PairingState copyWith({
    PairingStage? stage,
    List<DiscoveredDevice>? found,
    DiscoveredDevice? connectingTo,
    AppFailure? failure,
    ApiDevice? paired,
    bool? showAll,
    bool clearConnectingTo = false,
    bool clearFailure = false,
  }) {
    return PairingState(
      stage: stage ?? this.stage,
      found: found ?? this.found,
      connectingTo: clearConnectingTo
          ? null
          : (connectingTo ?? this.connectingTo),
      failure: clearFailure ? null : (failure ?? this.failure),
      paired: paired ?? this.paired,
      showAll: showAll ?? this.showAll,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PairingState &&
          other.stage == stage &&
          listEquals(other.found, found) &&
          other.connectingTo == connectingTo &&
          other.failure == failure &&
          other.paired == paired &&
          other.showAll == showAll;

  @override
  int get hashCode => Object.hash(
    stage,
    Object.hashAll(found),
    connectingTo,
    failure,
    paired,
    showAll,
  );
}

/// Drives scan → verify → register for one device family.
///
/// The invariant this exists to hold: **a device is never registered with
/// Perseus until it has actually answered.** Registering straight off a scan
/// result would let a driver pair a device they cannot talk to, and only find
/// out at the track.
///
/// It owns the radio and nothing else. What a successful verify is worth —
/// the `POST`, the queue behind it when there is no signal, and writing the
/// device down before this screen pops — belongs to
/// [DevicesController.pairVerified], which is the thing that survives a
/// force-stop.
class PairingController
    extends AutoDisposeFamilyNotifier<PairingState, ApiDeviceType> {
  StreamSubscription<DiscoveredDevice>? _scan;

  BluetoothService get _bluetooth => ref.read(bluetoothServiceProvider);

  DevicesController get _devices =>
      ref.read(devicesControllerProvider.notifier);

  @override
  PairingState build(ApiDeviceType arg) {
    ref.onDispose(() {
      unawaited(_scan?.cancel());
    });
    return const PairingState();
  }

  /// Starts scanning. The caller has already established that the radio is
  /// available; a scan without it fails on the stream and is reported there.
  Future<void> start() => _beginScan();

  Future<void> rescan() => _beginScan();

  /// Scans again without the name filter, for an adapter sold under a name
  /// nobody has told us about.
  Future<void> showAll() {
    state = state.copyWith(showAll: true);
    return _beginScan();
  }

  Future<void> _beginScan() async {
    await _scan?.cancel();
    state = state.copyWith(
      stage: PairingStage.scanning,
      found: const <DiscoveredDevice>[],
      clearFailure: true,
      clearConnectingTo: true,
    );

    _scan = _bluetooth
        .scan(arg, showAll: state.showAll)
        .listen(
          (DiscoveredDevice device) {
            final List<DiscoveredDevice> next =
                <DiscoveredDevice>[
                  for (final DiscoveredDevice existing in state.found)
                    if (existing.platformId != device.platformId) existing,
                  device,
                ]..sort(
                  (DiscoveredDevice a, DiscoveredDevice b) =>
                      b.rssi.compareTo(a.rssi),
                );
            state = state.copyWith(found: next);
          },
          onDone: () {
            _scan = null;
            if (state.stage == PairingStage.scanning) {
              state = state.copyWith(stage: PairingStage.idle);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('Orion: pairing scan failed: $error');
            debugPrintStack(stackTrace: stackTrace);
            state = state.copyWith(
              stage: PairingStage.idle,
              failure: BluetoothFailure(
                BluetoothFailureReason.unknown,
                cause: error,
                stackTrace: stackTrace,
              ),
            );
          },
        );
  }

  /// Connects to [device], proves it answers, then registers it.
  ///
  /// On any failure the link is dropped again — a half-open connection to a
  /// device we did not register would hold the radio against the next attempt
  /// and show a connected pill for a device that isn't on the account.
  Future<void> pair(DiscoveredDevice device) async {
    // Read now: the screen can be left while the device is answering.
    final Analytics analytics = ref.read(analyticsProvider);
    await _scan?.cancel();
    _scan = null;
    state = state.copyWith(
      stage: PairingStage.connecting,
      connectingTo: device,
      clearFailure: true,
    );

    final Result<VerifiedDevice> verified = await _bluetooth.verify(device);
    switch (verified) {
      case Err<VerifiedDevice>(:final AppFailure failure):
        // `failure` renders as one plain sentence on screen. Its `cause` is
        // where the actual BLE exception lives, and nothing else ever prints
        // it — so a pairing that failed in the field is undiagnosable without
        // this line.
        debugPrint(
          'Orion: pairing verify rejected ${device.platformId}: $failure',
        );
        analytics.log(
          AnalyticsEvent.devicePairingFailed(type: arg.name, failure: failure),
        );
        state = state.copyWith(
          stage: PairingStage.idle,
          failure: failure,
          clearConnectingTo: true,
        );
        return;

      case Ok<VerifiedDevice>(:final VerifiedDevice value):
        state = state.copyWith(stage: PairingStage.registering);

        final Result<ApiDevice> registered = await _devices.pairVerified(
          deviceType: value.type,
          deviceName: value.name,
          hardwareId: value.hardwareId,
        );

        switch (registered) {
          // Paired, and already written down — with a real id if Perseus
          // answered, a provisional one if it could not be reached. The link
          // stays open either way, because the device is paired as far as this
          // phone is concerned and that is the half that matters at a track.
          case Ok<ApiDevice>(:final ApiDevice value):
            analytics.log(AnalyticsEvent.devicePaired(type: arg.name));
            state = state.copyWith(
              stage: PairingStage.paired,
              paired: value,
              clearConnectingTo: true,
            );

          case Err<ApiDevice>(:final AppFailure failure):
            // The device answered and Perseus refused it, which is a wholly
            // different failure from the radio one above and reaches the
            // driver through the same single-sentence notice.
            debugPrint(
              'Orion: Perseus refused ${value.type.name} ${value.hardwareId} '
              '(identity: ${value.identitySource.name}): $failure',
            );
            analytics.log(
              AnalyticsEvent.devicePairingFailed(
                type: arg.name,
                failure: failure,
              ),
            );
            // Registration failed, so the link we opened to verify is now
            // orphaned. Drop it.
            await _bluetooth.disconnect(value.hardwareId);
            state = state.copyWith(
              stage: PairingStage.idle,
              failure: failure,
              clearConnectingTo: true,
            );
        }
    }
  }
}

final AutoDisposeNotifierProviderFamily<
  PairingController,
  PairingState,
  ApiDeviceType
>
pairingControllerProvider =
    AutoDisposeNotifierProviderFamily<
      PairingController,
      PairingState,
      ApiDeviceType
    >(PairingController.new, name: 'pairingController');
