import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/features/devices/application/device_cache.dart';
import 'package:orion/features/devices/application/devices_controller.dart';
import 'package:orion/features/devices/application/pairing_controller.dart';
import 'package:orion/features/devices/application/pending_device_op.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';

import '../support/fake_bluetooth_service.dart';
import 'devices_controller_test.dart' show deviceJson, makeContainer;

/// The RaceBox a driver holds in the paddock, as the scan reports it.
const DiscoveredDevice _raceBox = DiscoveredDevice(
  platformId: '11:22:33:44:55:66',
  name: 'RaceBox Mini 3344',
  rssi: -42,
  type: ApiDeviceType.raceBoxMini,
);

/// Pairs [_raceBox] over the radio, through the real pairing flow.
///
/// Goes through [PairingController] rather than calling `addPaired` directly
/// because *when* the device is written down is the thing under test, and only
/// the real flow can get that wrong.
Future<void> _pairOverTheRadio(ProviderContainer container) async {
  // The pairing controller is auto-dispose; a listener keeps it alive across
  // the awaits, exactly as the screen's `watch` does.
  container.listen<PairingState>(
    pairingControllerProvider(ApiDeviceType.raceBoxMini),
    (PairingState? previous, PairingState next) {},
  );
  await container
      .read(pairingControllerProvider(ApiDeviceType.raceBoxMini).notifier)
      .pair(_raceBox);
}

/// A device paired over the radio while Perseus was unreachable: real
/// hardware, real name, and an id this phone minted.
ApiDevice _localDevice({String? id}) => ApiDevice(
  id: id ?? newLocalDeviceId(),
  deviceType: ApiDeviceType.raceBoxMini,
  deviceName: 'RaceBox Mini 3344',
  hardwareId: '11:22:33:44:55:66',
);

ApiDevice _serverDevice() => ApiDevice.fromJson(deviceJson());

void main() {
  test('a cold launch paints the cached list with no network at all', () async {
    final KeyValueStore prefs = InMemoryKeyValueStore();
    await DeviceCache(prefs).write(
      devices: <ApiDevice>[_serverDevice()],
      pending: const <PendingDeviceOp>[],
    );

    // An empty script: touching the network at all throws "ran out of
    // responses". The list has to be there in the same turn the provider
    // builds, or the paddock case is still a spinner.
    final ProviderContainer container = makeContainer(
      script: <Object?>[],
      prefs: prefs,
    );

    final DevicesState state = container.read(devicesControllerProvider);
    expect(state.devices, hasLength(1));
    expect(state.hasLoaded, isTrue, reason: 'a cached list is an answer');
  });

  test('pairing offline queues the registration and shows the card', () async {
    final KeyValueStore prefs = InMemoryKeyValueStore();
    final ProviderContainer container = makeContainer(
      script: <Object?>[],
      prefs: prefs,
    );
    final ApiDevice paired = _localDevice();

    await container.read(devicesControllerProvider.notifier).addPaired(paired);

    final DevicesState state = container.read(devicesControllerProvider);
    expect(state.devices.single.hardwareId, '11:22:33:44:55:66');
    expect(state.pending.single.deviceId, paired.id);
    // Survives the launch it was made in — the flush usually happens on a
    // later one, driving home.
    expect(DeviceCache(prefs).read().pending, hasLength(1));
  });

  test('the flush sends the pairing and adopts the server id', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[deviceJson(id: 'device-9', type: 1)],
    );
    final ApiDevice paired = _localDevice();
    await container.read(devicesControllerProvider.notifier).addPaired(paired);

    final int cleared = await container
        .read(devicesControllerProvider.notifier)
        .flushPending();

    final DevicesState state = container.read(devicesControllerProvider);
    expect(cleared, 1);
    expect(state.pending, isEmpty);
    // The provisional id is gone: a later unpair has to name something the
    // server recognises.
    expect(state.devices.single.id, 'device-9');
    expect(isLocalDeviceId(state.devices.single.id), isFalse);
  });

  test('unpairing offline removes the device and queues the delete', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        const NetworkFailure(),
      ],
      bluetooth: bluetooth,
    );
    await container.read(devicesControllerProvider.notifier).load();

    final DeviceRemoval removal = await container
        .read(devicesControllerProvider.notifier)
        .remove(_serverDevice());

    final DevicesState state = container.read(devicesControllerProvider);
    expect(removal.didRemove, isTrue);
    expect(state.devices, isEmpty);
    expect(state.removalFailure, isNull, reason: 'offline is not a refusal');
    expect(state.pending.single.kind, PendingDeviceOpKind.unpair);
  });

  test('a refusal is not queued — the row stays and says why', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        const ServerFailure(statusCode: 500),
      ],
    );
    await container.read(devicesControllerProvider.notifier).load();

    final DeviceRemoval removal = await container
        .read(devicesControllerProvider.notifier)
        .remove(_serverDevice());

    final DevicesState state = container.read(devicesControllerProvider);
    expect(removal.didRemove, isFalse);
    expect(state.devices, hasLength(1));
    expect(state.removalFailure, isA<ServerFailure>());
    expect(state.pending, isEmpty, reason: 'the server answered, and said no');
  });

  test('unpairing a device that never shipped cancels the pair', () async {
    // Nothing in the script: a POST that was never sent has no DELETE to
    // follow it, and reaching the network here would throw.
    final ProviderContainer container = makeContainer(script: <Object?>[]);
    final ApiDevice paired = _localDevice();
    await container.read(devicesControllerProvider.notifier).addPaired(paired);

    await container.read(devicesControllerProvider.notifier).remove(paired);

    final DevicesState state = container.read(devicesControllerProvider);
    expect(state.devices, isEmpty);
    expect(state.pending, isEmpty);
  });

  test('a fetch cannot resurrect a device unpaired offline', () async {
    // The list endpoint hard-filters deleted rows and reports no tombstones,
    // so a device whose DELETE is still queued comes back looking alive.
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        const NetworkFailure(), // the delete
        const NetworkFailure(), // the flush at the top of the next load
        <Object?>[deviceJson()], // the server, still unaware
      ],
    );
    await container.read(devicesControllerProvider.notifier).load();
    await container
        .read(devicesControllerProvider.notifier)
        .remove(_serverDevice());

    await container.read(devicesControllerProvider.notifier).load();

    expect(container.read(devicesControllerProvider).devices, isEmpty);
  });

  test('a queued change waits out a busy or failing server', () async {
    for (final AppFailure failure in const <AppFailure>[
      ServerFailure(statusCode: 429),
      ServerFailure(statusCode: 500),
      ServerFailure(statusCode: 503),
      UnauthorizedFailure(),
    ]) {
      final ProviderContainer container = makeContainer(
        script: <Object?>[failure, deviceJson()],
      );
      final DevicesController devices = container.read(
        devicesControllerProvider.notifier,
      );
      await devices.addPaired(_localDevice());

      expect(await devices.flushPending(), 0, reason: '$failure');
      DevicesState state = container.read(devicesControllerProvider);
      expect(state.devices, hasLength(1), reason: '$failure');
      expect(state.pending, hasLength(1), reason: '$failure');
      expect(state.queueFailure, isNull, reason: '$failure');

      expect(await devices.flushPending(), 1, reason: '$failure');
      state = container.read(devicesControllerProvider);
      expect(isLocalDeviceId(state.devices.single.id), isFalse);
      expect(state.pending, isEmpty);
    }
  });

  test('a queued pairing the server refuses drops the local device', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[const ServerFailure(statusCode: 400)],
    );
    await container
        .read(devicesControllerProvider.notifier)
        .addPaired(_localDevice());

    await container.read(devicesControllerProvider.notifier).flushPending();

    final DevicesState state = container.read(devicesControllerProvider);
    // Keeping a card for a device the account does not hold is exactly the
    // lie the server-first ordering exists to prevent.
    expect(state.devices, isEmpty);
    expect(state.pending, isEmpty);
    expect(state.queueFailure, isA<ServerFailure>());
  });

  test('only a request that was never sent keeps its place', () async {
    for (final (AppFailure failure, bool kept) in const <(AppFailure, bool)>[
      (TokenUnavailableFailure(), true),
      // The server answered, and the answer could not be made sense of.
      (UnknownFailure(), false),
    ]) {
      final ProviderContainer container = makeContainer(
        script: <Object?>[failure],
      );
      final DevicesController devices = container.read(
        devicesControllerProvider.notifier,
      );
      await devices.addPaired(_localDevice());

      await devices.flushPending();

      expect(
        container.read(devicesControllerProvider).pending.isNotEmpty,
        kept,
        reason: '$failure',
      );
    }
  });

  test('a flush with no network leaves the whole queue alone', () async {
    // One failure in the script, two ops queued: if the flush walked past the
    // first it would run out of responses, and each attempt costs a full
    // connect timeout on a dead network.
    final ProviderContainer container = makeContainer(
      script: <Object?>[const NetworkFailure()],
    );
    final DevicesController devices = container.read(
      devicesControllerProvider.notifier,
    );
    await devices.addPaired(_localDevice(id: newLocalDeviceId()));
    await devices.addPaired(
      ApiDevice(
        id: newLocalDeviceId(),
        deviceType: ApiDeviceType.veepeak,
        deviceName: 'Veepeak',
        hardwareId: 'AA:AA:AA:AA:AA:AA',
      ),
    );

    final int cleared = await devices.flushPending();

    expect(cleared, 0);
    expect(container.read(devicesControllerProvider).pending, hasLength(2));
  });

  group('surviving a force-stop', () {
    test('a pairing made offline is on disk before the screen pops', () async {
      // The scenario this whole design is for: a driver pairs a logger in a
      // paddock, the app is force-stopped or killed for memory before it ever
      // sees a connection, and the next launch has to behave as though the
      // pairing happened — because it did. It happened over the radio, which
      // needed no network at all.
      final KeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer paddock = makeContainer(
        script: <Object?>[const NetworkFailure()],
        bluetooth: FakeBluetoothService(
          scanResults: <DiscoveredDevice>[_raceBox],
        ),
        prefs: prefs,
      );

      await _pairOverTheRadio(paddock);

      // Nothing called `addPaired`, and no screen has popped. The write
      // happened where the pairing did.
      expect(DeviceCache(prefs).read().devices, hasLength(1));

      // The force-stop: a wholly new container over the same disk, which is
      // all a relaunch is.
      final ProviderContainer relaunch = makeContainer(
        script: <Object?>[],
        prefs: prefs,
      );
      final DevicesState state = relaunch.read(devicesControllerProvider);

      expect(state.devices.single.hardwareId, '11:22:33:44:55:66');
      expect(isLocalDeviceId(state.devices.single.id), isTrue);
      expect(state.pending, hasLength(1), reason: 'the POST is still owed');
      // The half that actually matters at a track: the mirror a session reads
      // to decide what to record from. Without this the driver relaunches to
      // a listed RaceBox that the lap timer ignores in favour of the phone.
      expect(
        relaunch.read(pairedGpsDeviceProvider)?.hardwareId,
        '11:22:33:44:55:66',
      );
      expect(
        relaunch.read(gpsSourcePreferenceProvider),
        GpsSourcePreference.device,
      );
    });

    test('the relaunch is what finally sends the pairing', () async {
      final KeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer paddock = makeContainer(
        script: <Object?>[const NetworkFailure()],
        bluetooth: FakeBluetoothService(
          scanResults: <DiscoveredDevice>[_raceBox],
        ),
        prefs: prefs,
      );
      await _pairOverTheRadio(paddock);

      // Driving home, with signal.
      final ProviderContainer relaunch = makeContainer(
        script: <Object?>[
          deviceJson(id: 'device-9', type: 1, mac: '11:22:33:44:55:66'),
        ],
        prefs: prefs,
      );
      final int cleared = await relaunch
          .read(devicesControllerProvider.notifier)
          .flushPending();

      expect(cleared, 1);
      final DevicesState state = relaunch.read(devicesControllerProvider);
      expect(state.pending, isEmpty);
      expect(state.devices.single.id, 'device-9');
      // And the swap is on disk too, so a third launch does not replay it.
      final DeviceSnapshot stored = DeviceCache(prefs).read();
      expect(stored.devices.single.id, 'device-9');
      expect(stored.pending, isEmpty);
    });

    test('an unpair made offline is not undone by the relaunch', () async {
      // The list and the queue have to survive as one. A device dropped from
      // the list with no queued delete comes straight back on the next fetch,
      // and a queued delete whose device is still listed is a phantom the lap
      // timer would try to record from.
      final KeyValueStore prefs = InMemoryKeyValueStore();
      final ApiDevice raceBox = ApiDevice.fromJson(
        deviceJson(type: 1, mac: '11:22:33:44:55:66'),
      );
      final ProviderContainer paddock = makeContainer(
        script: <Object?>[
          <Object?>[deviceJson(type: 1, mac: '11:22:33:44:55:66')],
          const NetworkFailure(),
        ],
        prefs: prefs,
      );
      await paddock.read(devicesControllerProvider.notifier).load();
      await paddock.read(devicesControllerProvider.notifier).remove(raceBox);

      final ProviderContainer relaunch = makeContainer(
        script: <Object?>[],
        prefs: prefs,
      );
      final DevicesState state = relaunch.read(devicesControllerProvider);

      expect(state.devices, isEmpty);
      expect(state.pending.single.kind, PendingDeviceOpKind.unpair);
      expect(state.pending.single.deviceId, 'device-1');
      // Forgotten by the recorder too, or the next session would still open a
      // link to a device the driver removed.
      expect(relaunch.read(pairedGpsDeviceProvider)?.hardwareId, isNull);
    });

    test('a queue written by the previous build is not dropped', () async {
      // The two-key cache this replaced. Losing its list would cost nothing —
      // a fetch replaces it — but losing its queue would silently discard a
      // pairing the driver was told had succeeded.
      final KeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString(
        DeviceCache.legacyDevicesKey,
        '[${jsonEncode(_localDevice(id: 'local-legacy').toJson())}]',
      );
      await prefs.setString(
        DeviceCache.legacyPendingKey,
        '[${jsonEncode(PendingDeviceOp.pair(
          device: _localDevice(id: 'local-legacy'),
          queuedAt: DateTime.utc(2026, 8, 30),
        ).toJson())}]',
      );

      final DeviceSnapshot snapshot = DeviceCache(prefs).read();

      expect(snapshot.devices.single.id, 'local-legacy');
      expect(snapshot.pending.single.kind, PendingDeviceOpKind.pair);
    });
  });
}
