import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_information.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:racebox_ble/racebox_ble.dart' hide DeviceInformation;
import 'package:racebox_ble/racebox_ble.dart'
    as spring
    show DeviceInformationUuids;

import '../support/fake_ble_backend.dart';

const String hardwareId = 'RACEBOX-3241059358';

FakeBleBackend backendWithRaceBox() => FakeBleBackend(
  devices: <BleDevice>[
    const BleDevice(id: 'plat-1', name: 'RaceBox Mini 3241059358', rssi: -40),
  ],
);

/// What a RaceBox Mini publishes on `0x180a`.
void seedDeviceInformation(FakeBleConnection connection) {
  connection.characteristicValues.addAll(<String, List<int>>{
    spring.DeviceInformationUuids.modelNumber: utf8.encode('RaceBox Mini'),
    spring.DeviceInformationUuids.serialNumber: utf8.encode('3241059358'),
    spring.DeviceInformationUuids.firmwareRevision: utf8.encode('2.3'),
    spring.DeviceInformationUuids.hardwareRevision: utf8.encode('4.1'),
    spring.DeviceInformationUuids.manufacturer: utf8.encode('RaceBox'),
  });
}

/// The next emission carrying an entry for [hardwareId], so a test does not
/// race the read that happens off the connect.
Future<DeviceInformation> awaitInformation(SpringBluetoothService service) {
  return service
      .deviceInformation()
      .firstWhere(
        (Map<String, DeviceInformation> all) => all.containsKey(hardwareId),
      )
      .then((Map<String, DeviceInformation> all) => all[hardwareId]!);
}

void main() {
  group('SpringBluetoothService device information', () {
    test('reads the service off the standby link', () async {
      final FakeBleBackend backend = backendWithRaceBox();
      backend.connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1');
      seedDeviceInformation(backend.connections['plat-1']!);

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);

      expect(
        await published,
        const DeviceInformation(
          modelNumber: 'RaceBox Mini',
          serialNumber: '3241059358',
          firmwareRevision: '2.3',
          hardwareRevision: '4.1',
          manufacturer: 'RaceBox',
        ),
      );
    });

    test('publishes what a partial device carries and nothing else', () async {
      final FakeBleBackend backend = backendWithRaceBox();
      final FakeBleConnection connection = FakeBleConnection(
        deviceId: 'plat-1',
      );
      connection.characteristicValues[spring
          .DeviceInformationUuids
          .firmwareRevision] = utf8.encode(
        '2.3',
      );
      backend.connections['plat-1'] = connection;

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);

      final DeviceInformation info = await published;
      expect(info.firmwareRevision, '2.3');
      expect(info.serialNumber, isNull);
      expect(info.modelNumber, isNull);
    });

    test('survives a disconnect, because it was never a reading', () async {
      final FakeBleBackend backend = backendWithRaceBox();
      backend.connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1');
      seedDeviceInformation(backend.connections['plat-1']!);

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);
      await published;

      await service.disconnect(hardwareId);

      expect(
        service.currentDeviceInformation[hardwareId]?.firmwareRevision,
        '2.3',
      );
    });

    test('is not re-read on a reconnect', () async {
      // Nothing here can change while a link is up, and a firmware flash drops
      // the connection — so five round trips on every reconnect would only
      // confirm what is already on screen.
      final FakeBleBackend backend = backendWithRaceBox();
      final FakeBleConnection connection = FakeBleConnection(
        deviceId: 'plat-1',
      );
      seedDeviceInformation(connection);
      backend.connections['plat-1'] = connection;

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);
      await published;
      final int firstPass = connection.reads.length;

      await service.disconnect(hardwareId);
      backend.connections['plat-1'] = connection;
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);
      await Future<void>.delayed(Duration.zero);

      expect(firstPass, 5);
      expect(connection.reads, hasLength(firstPass));
    });

    test('unpairing drops it, unlike disconnecting', () async {
      // The device is leaving the account. Keeping its serial number would
      // reattach it to whatever next claims the identifier.
      final FakeBleBackend backend = backendWithRaceBox();
      backend.connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1');
      seedDeviceInformation(backend.connections['plat-1']!);

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.connect(hardwareId, ApiDeviceType.raceBoxMini);
      await published;

      await service.forget(hardwareId);

      expect(service.currentDeviceInformation, isEmpty);
    });

    test('a VEEPEAK is never asked', () async {
      // Generic ELM327 clones publish no Device Information Service, and five
      // reads returning null is five round trips on a link the OBD layer is
      // about to take over.
      final FakeBleBackend backend = FakeBleBackend(
        devices: <BleDevice>[
          const BleDevice(id: 'plat-2', name: 'VEEPEAK', rssi: -50),
        ],
      );
      final FakeBleConnection connection = FakeBleConnection(
        deviceId: 'plat-2',
      );
      backend.connections['plat-2'] = connection;

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      await service.connect('PLAT-2', ApiDeviceType.veepeak);
      await Future<void>.delayed(Duration.zero);

      expect(connection.reads, isEmpty);
      expect(service.currentDeviceInformation, isEmpty);
    });

    test(
      'a failed read leaves no entry, so the next connect asks again',
      () async {
        // Absence must keep meaning "not answered yet". Caching an empty record
        // off a link that died mid-read would stop us ever asking.
        final FakeBleBackend backend = backendWithRaceBox();
        final FakeBleConnection connection = FakeBleConnection(
          deviceId: 'plat-1',
        );
        seedDeviceInformation(connection);
        connection.drop();
        backend.connections['plat-1'] = connection;

        final SpringBluetoothService service = SpringBluetoothService(backend);
        addTearDown(service.dispose);

        await service.connect(hardwareId, ApiDeviceType.raceBoxMini);
        await Future<void>.delayed(Duration.zero);

        expect(service.currentDeviceInformation, isEmpty);
      },
    );

    test('a pairing verify reads it too', () async {
      final FakeBleBackend backend = backendWithRaceBox();
      backend.connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1');
      seedDeviceInformation(backend.connections['plat-1']!);

      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final Future<DeviceInformation> published = awaitInformation(service);
      await service.verify(
        const DiscoveredDevice(
          platformId: 'plat-1',
          name: 'RaceBox Mini 3241059358',
          rssi: -40,
          type: ApiDeviceType.raceBoxMini,
        ),
      );

      expect((await published).serialNumber, '3241059358');
    });
  });
}
