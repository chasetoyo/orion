import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/devices/application/devices_controller.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

Map<String, Object?> deviceJson({
  String id = 'device-1',
  int type = 2,
  String name = 'My Veepeak',
  String mac = 'AA:BB:CC:DD:EE:FF',
}) {
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'device_type': type,
    'device_name': name,
    'mac_address': mac,
  };
}

ProviderContainer makeContainer({
  required List<Object?> script,
  FakeBluetoothService? bluetooth,
  KeyValueStore? prefs,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(ScriptedHttpService(script)),
      bluetoothServiceProvider.overrideWithValue(
        bluetooth ?? FakeBluetoothService(),
      ),
      keyValueStoreProvider.overrideWithValue(prefs ?? InMemoryKeyValueStore()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('load fills the list from the API', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson(), deviceJson(id: 'device-2', name: 'Spare')],
      ],
    );

    await container.read(devicesControllerProvider.notifier).load();

    final DevicesState state = container.read(devicesControllerProvider);
    expect(state.devices, hasLength(2));
    expect(state.hasLoaded, isTrue);
    expect(state.failure, isNull);
  });

  test('a failed load keeps whatever was already listed', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        const NetworkFailure(),
      ],
    );
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );

    await controller.load();
    await controller.load();

    final DevicesState state = container.read(devicesControllerProvider);
    // A driver in a paddock with no signal should still see which devices
    // they own, rather than an empty list implying they own none.
    expect(state.devices, hasLength(1));
    expect(state.failure, isA<NetworkFailure>());
  });

  // The invariant the whole removal flow exists to protect.
  test('a failed DELETE leaves the device in the list', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        const ServerFailure(statusCode: 500),
      ],
      bluetooth: bluetooth,
    );
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );
    await controller.load();

    final ApiDevice device = container
        .read(devicesControllerProvider)
        .devices
        .single;
    final DeviceRemoval removal = await controller.remove(device);

    expect(removal.didRemove, isFalse);
    expect(container.read(devicesControllerProvider).devices, hasLength(1));
    expect(
      container.read(devicesControllerProvider).removalFailure,
      isA<ServerFailure>(),
    );
    // And nothing local was touched: unpairing the radio for a device the
    // account still holds would strand it.
    expect(bluetooth.forgotten, isEmpty);
  });

  test('a successful DELETE drops the row and forgets the device', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        null,
      ],
      bluetooth: bluetooth,
    );
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );
    await controller.load();

    final ApiDevice device = container
        .read(devicesControllerProvider)
        .devices
        .single;
    final DeviceRemoval removal = await controller.remove(device);

    expect(removal.didRemove, isTrue);
    expect(removal.bondCleared, isTrue);
    expect(container.read(devicesControllerProvider).devices, isEmpty);
    expect(bluetooth.forgotten, <String>['AA:BB:CC:DD:EE:FF']);
  });

  test('reports when the OS bond could not be cleared', () async {
    // iOS: Core Bluetooth exposes no API for clearing a bond, so the screen
    // has to tell the user to finish the job in system settings rather than
    // claim it is done.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..bondRemovalSupported = false;
    final ProviderContainer container = makeContainer(
      script: <Object?>[
        <Object?>[deviceJson()],
        null,
      ],
      bluetooth: bluetooth,
    );
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );
    await controller.load();

    final DeviceRemoval removal = await controller.remove(
      container.read(devicesControllerProvider).devices.single,
    );

    expect(removal.didRemove, isTrue);
    expect(removal.bondCleared, isFalse);
  });

  test('refreshManually throttles a second pull inside the cooldown', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      <Object?>[deviceJson()],
      <Object?>[deviceJson()],
    ]);
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        bluetoothServiceProvider.overrideWithValue(FakeBluetoothService()),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );

    final DateTime now = DateTime.utc(2026, 7, 31, 12);
    await controller.refreshManually(now: now);
    await controller.refreshManually(now: now.add(const Duration(seconds: 5)));

    // The second pull still resolved — the gesture gets its animation — but
    // never reached the network the user hit five seconds ago.
    expect(http.paths, hasLength(1));
  });

  test('addPaired shows a new device without a round trip', () async {
    final ProviderContainer container = makeContainer(
      script: <Object?>[<Object?>[]],
    );
    final DevicesController controller = container.read(
      devicesControllerProvider.notifier,
    );
    await controller.load();

    await controller.addPaired(ApiDevice.fromJson(deviceJson()));

    expect(container.read(devicesControllerProvider).devices, hasLength(1));
    // Idempotent: a stray second call must not duplicate the card.
    await controller.addPaired(ApiDevice.fromJson(deviceJson()));
    expect(container.read(devicesControllerProvider).devices, hasLength(1));
  });

  // The recorder reads this at a track, where the devices endpoint is
  // unreachable, so the list has to leave a usable trace behind it.
  group('remembering the paired RaceBox', () {
    test('a loaded RaceBox is written to local storage', () async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer container = makeContainer(
        script: <Object?>[
          <Object?>[
            deviceJson(id: 'rb', type: 1, name: 'RaceBox', mac: 'RB-123456'),
          ],
        ],
        prefs: prefs,
      );

      await container.read(devicesControllerProvider.notifier).load();

      expect(prefs.getString(pairedRaceBoxKey), 'RB-123456');
    });

    test('a list with no RaceBox clears it', () async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore()
        ..setString(pairedRaceBoxKey, 'RB-STALE');
      final ProviderContainer container = makeContainer(
        script: <Object?>[
          <Object?>[deviceJson()],
        ],
        prefs: prefs,
      );

      await container.read(devicesControllerProvider.notifier).load();

      // Unpaired on another phone: the recorder must stop waiting for a box
      // this account no longer owns.
      expect(prefs.getString(pairedRaceBoxKey), isNull);
    });

    test('removing the RaceBox forgets it', () async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer container = makeContainer(
        script: <Object?>[
          <Object?>[
            deviceJson(id: 'rb', type: 1, name: 'RaceBox', mac: 'RB-123456'),
          ],
          null,
        ],
        prefs: prefs,
      );
      final DevicesController controller = container.read(
        devicesControllerProvider.notifier,
      );
      await controller.load();

      await controller.remove(
        container.read(devicesControllerProvider).devices.single,
      );

      expect(prefs.getString(pairedRaceBoxKey), isNull);
    });

    test('a refused removal keeps it remembered', () async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer container = makeContainer(
        script: <Object?>[
          <Object?>[
            deviceJson(id: 'rb', type: 1, name: 'RaceBox', mac: 'RB-123456'),
          ],
          const ServerFailure(statusCode: 500),
        ],
        prefs: prefs,
      );
      final DevicesController controller = container.read(
        devicesControllerProvider.notifier,
      );
      await controller.load();

      await controller.remove(
        container.read(devicesControllerProvider).devices.single,
      );

      // The account still holds the device, so the next session should still
      // record from it.
      expect(prefs.getString(pairedRaceBoxKey), 'RB-123456');
    });

    test('pairing one remembers it without a round trip', () async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      final ProviderContainer container = makeContainer(
        script: <Object?>[<Object?>[]],
        prefs: prefs,
      );
      final DevicesController controller = container.read(
        devicesControllerProvider.notifier,
      );
      await controller.load();

      await controller.addPaired(
        ApiDevice.fromJson(
          deviceJson(id: 'rb', type: 1, name: 'RaceBox', mac: 'RB-123456'),
        ),
      );

      expect(prefs.getString(pairedRaceBoxKey), 'RB-123456');
    });
  });

  group('ApiDevice', () {
    test('labels a canonical MAC as a MAC', () {
      final ApiDevice device = ApiDevice.fromJson(deviceJson());
      expect(device.isMacAddress, isTrue);
    });

    test('does not label a CoreBluetooth UUID as a MAC', () {
      // The goldcrust trap: `remoteId` rendered under a "MAC Address" heading
      // is correct on Android and wrong on iOS.
      final ApiDevice device = ApiDevice.fromJson(
        deviceJson(mac: 'E1F5A2B3-4C6D-4F1E-9A2B-7C3D5E8F1A2B'),
      );
      expect(device.isMacAddress, isFalse);
    });

    test('maps an unknown device_type rather than throwing', () {
      // Perseus can grow a code before the app ships support for it.
      final ApiDevice device = ApiDevice.fromJson(deviceJson(type: 99));
      expect(device.deviceType, ApiDeviceType.unknown);
      expect(device.deviceType.isSupported, isFalse);
    });
  });
}
