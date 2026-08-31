import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/features/devices/application/device_cache.dart';
import 'package:orion/features/devices/application/devices_controller.dart';
import 'package:orion/features/devices/application/pending_device_op.dart';
import 'package:orion/services/api/models/api_device.dart';

import '../support/fake_bluetooth_service.dart';
import 'devices_controller_test.dart' show deviceJson, makeContainer;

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
    await DeviceCache(prefs).writeDevices(<ApiDevice>[_serverDevice()]);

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
    expect(state.isPending(paired), isTrue);
    // Survives the launch it was made in — the flush usually happens on a
    // later one, driving home.
    expect(DeviceCache(prefs).readPending(), hasLength(1));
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

  test('a queued pairing the server refuses drops the local device', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        const ServerFailure(
          statusCode: 409,
          serverMessage: 'device type already paired',
        ),
      ],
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
    expect(state.queueFailure, isA<DeviceConflictFailure>());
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
}
