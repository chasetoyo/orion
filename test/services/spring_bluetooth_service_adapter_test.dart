import 'package:elm327_obd_bluetooth/elm327_obd_bluetooth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';

import '../support/fake_ble_backend.dart';

const DiscoveredDevice _picked = DiscoveredDevice(
  platformId: 'plat-1',
  name: 'HM-10',
  rssi: -50,
  type: ApiDeviceType.veepeak,
);

SpringBluetoothService _service(FakeBleBackend backend) {
  final SpringBluetoothService service = SpringBluetoothService(
    backend,
    // An adapter being paired gets a quarter of this to answer.
    obdInitTimeout: const Duration(milliseconds: 200),
  );
  addTearDown(service.dispose);
  return service;
}

Future<List<String>> _names(
  List<String> advertised, {
  bool showAll = false,
}) async {
  final FakeBleBackend backend = FakeBleBackend(
    devices: <BleDevice>[
      for (final String name in advertised)
        BleDevice(id: name, name: name, rssi: -50),
    ],
  );
  return (await _service(
        backend,
      ).scan(ApiDeviceType.veepeak, showAll: showAll).toList())
      .map((DiscoveredDevice d) => d.name)
      .toList();
}

void main() {
  const List<String> adapters = <String>[
    'OBDII',
    'VEEPEAK',
    'OBDLink CX',
    'IOS-Vlink',
    'vLinker MC',
    'V-LINK',
    'Vgate iCar Pro',
    'CARISTA',
    'BlueDriver',
    'FIXD',
    'UniCarScan',
    'LELink',
    'KONNWEI',
    'ELM327-BLE',
  ];
  const List<String> others = <String>[
    'HM-10',
    'BT04-A',
    'AirPods Pro',
    'RaceBox Mini 3241059358',
    'DRG70-123456',
  ];

  test('a scan offers the names adapters are sold under', () async {
    expect(await _names(<String>[...adapters, ...others]), adapters);
  });

  test('showing everything drops the filter, but not the need for a name', () {
    expect(
      _names(<String>[...adapters, ...others, '', ' '], showAll: true),
      completion(<String>[...adapters, ...others]),
    );
  });

  test(
    'a device that answers AT is paired, whatever service it is on',
    () async {
      for (final String service in <String>['fff0', '18f0', 'ffe0']) {
        final FakeBleBackend backend = FakeBleBackend()
          ..services['plat-1'] = service
          ..connections['plat-1'] = (FakeBleConnection(deviceId: 'plat-1')
            ..answersAsElm327 = true);

        final Result<VerifiedDevice> result = await _service(
          backend,
        ).verify(_picked);

        expect(result, isA<Ok<VerifiedDevice>>(), reason: service);
      }
    },
  );

  test('a paired adapter reads connected when its id is already '
      'uppercase, as on iOS', () async {
    const String id = '46BA5F72-C7A4-77DF-C38C-B88B235B3F90';
    final FakeBleBackend backend = FakeBleBackend()
      ..connections[id] = (FakeBleConnection(deviceId: id)
        ..answersAsElm327 = true);
    final SpringBluetoothService service = _service(backend);

    await service.verify(
      const DiscoveredDevice(
        platformId: id,
        name: 'VEEPEAK',
        rssi: -50,
        type: ApiDeviceType.veepeak,
      ),
    );

    expect(service.currentLinkStates, <String, DeviceLinkState>{
      id: DeviceLinkState.connected,
    });
  });

  test(
    'one that stays silent is named as not an adapter, and let go',
    () async {
      final FakeBleBackend backend = FakeBleBackend()
        ..connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1');
      final SpringBluetoothService service = _service(backend);

      final Result<VerifiedDevice> result = await service.verify(_picked);

      expect(
        ((result as Err<VerifiedDevice>).failure as NotAnObdAdapterFailure)
            .deviceName,
        'HM-10',
      );
      expect(
        backend.connections['plat-1']!.currentState,
        BleConnectionState.disconnected,
      );
      expect(
        service.currentLinkStates.values,
        isNot(contains(DeviceLinkState.connected)),
      );
    },
  );

  test('one with no serial port at all is refused the same way', () async {
    final FakeBleBackend backend = FakeBleBackend()
      ..services['plat-1'] = '180d';

    final Result<VerifiedDevice> result = await _service(
      backend,
    ).verify(_picked);

    expect(
      (result as Err<VerifiedDevice>).failure,
      isA<NotAnObdAdapterFailure>(),
    );
  });

  test('a paired adapter is found again under a name no list knows', () async {
    final FakeBleBackend backend = FakeBleBackend(
      devices: <BleDevice>[
        const BleDevice(id: 'plat-1', name: 'HM-10', rssi: -50),
      ],
    );
    final Result<void> result = await _service(
      backend,
    ).connect('PLAT-1', ApiDeviceType.veepeak);

    expect(result, isA<Ok<void>>());
  });
}
