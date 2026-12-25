import 'dart:async';

import 'package:dragy_ble/dragy_ble.dart' hide DeviceInformation;
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';

import '../support/fake_ble_backend.dart';

const String _id = 'DRAGY-123456';

const DiscoveredDevice _found = DiscoveredDevice(
  platformId: 'plat-1',
  name: 'DRG70-123456',
  rssi: -40,
  type: ApiDeviceType.dragy,
);

/// The NAV-PVT example from `dragy_ble`'s own tests, with the fix-OK bit set
/// that the original leaves clear.
List<int> _navPvt() {
  final List<int> packet = <int>[
    for (final String byte
        in '''
B5 62 01 07 5C 00 40 E2 01 00 EA 07 0C 12 08 00
00 00 00 00 00 00 00 00 00 00 03 00 00 0C 50 5E
1E 24 60 CA E0 21 00 00 00 00 90 D0 03 00 B0 04
00 00 D0 07 00 00 00 00 00 00 00 00 00 00 00 00
00 00 82 6C 00 00 40 54 89 00 64 00 00 00 40 0D
03 00 55 00 00 00 00 00 00 00 00 00 00 00 00 00
00 00 CA 23'''
            .split(RegExp(r'\s+')))
      int.parse(byte, radix: 16),
  ];
  packet[6 + 21] = 0x01;
  int a = 0;
  int b = 0;
  for (final int byte in packet.sublist(2, packet.length - 2)) {
    a = (a + byte) & 0xFF;
    b = (b + a) & 0xFF;
  }
  packet[packet.length - 2] = a;
  packet[packet.length - 1] = b;
  return packet;
}

FakeBleBackend _backendWithDragy() {
  final FakeBleBackend backend = FakeBleBackend(
    devices: <BleDevice>[
      const BleDevice(id: 'plat-1', name: 'DRG70-123456', rssi: -40),
      const BleDevice(id: 'plat-2', name: 'RaceBox Mini 3241059358', rssi: -30),
    ],
  );
  backend.connections['plat-1'] = FakeBleConnection(deviceId: 'plat-1')
    ..characteristicValues['fd03'] = <int>[0x12, 0x34, 0x99]
    ..characteristicValues['fd04'] = <int>[0x01, 0x54];
  return backend;
}

void main() {
  late FakeBleBackend backend;
  late SpringBluetoothService service;

  setUp(() {
    backend = _backendWithDragy();
    service = SpringBluetoothService(backend);
  });
  tearDown(() => service.dispose());

  test('a Dragy scan offers Dragys and nothing else', () async {
    expect(
      (await service.scan(ApiDeviceType.dragy).toList()).map(
        (DiscoveredDevice d) => d.name,
      ),
      <String>['DRG70-123456'],
    );
  });

  test('pairing unlocks it and records the id it advertises', () async {
    final Result<VerifiedDevice> result = await service.verify(_found);

    final VerifiedDevice device = (result as Ok<VerifiedDevice>).value;
    expect(device.hardwareId, _id);
    expect(device.identitySource, DeviceIdentitySource.deviceReported);
    expect(service.currentLinkStates[_id], DeviceLinkState.connected);

    // The handshake answer, and only that. The vendor's activation command
    // (UBX-CFG-OTP) is a permanent write to the unit and is never sent.
    final FakeBleConnection link = backend.connections['plat-1']!;
    expect(link.characteristicWrites.single.bytes, <int>[
      0x12,
      0x34,
      0x26,
      0x10,
    ]);
    expect(link.written, isEmpty);
  });

  test('fixes, signal and charge all come off the one link', () async {
    await service.connect(_id, ApiDeviceType.dragy);
    final List<PositionFix> fixes = <PositionFix>[];
    final StreamSubscription<PositionFix> session = service
        .gpsFixes(_id, ApiDeviceType.dragy)
        .listen(fixes.add);
    await pumpEventQueue();

    backend.connections['plat-1']!.emit(_navPvt());
    await pumpEventQueue();

    expect(fixes, hasLength(1));
    expect(fixes.single.position.latitude, closeTo(56.838, 1e-6));
    expect(fixes.single.position.longitude, closeTo(60.597, 1e-6));
    expect(fixes.single.accuracyM, 1.2);
    expect(fixes.single.satellites, 12);
    // It measures none, so none may be claimed.
    expect(fixes.single.acceleration, isNull);
    expect(
      service.currentGpsSignals[_id],
      const DeviceGpsSignal(satellites: 12, accuracyM: 1),
    );
    expect(
      service.currentBatteryLevels[_id],
      const DeviceBattery(percent: 84, isCharging: false),
    );
    expect(backend.connectCount, 1);

    await session.cancel();
    expect(service.currentLinkStates[_id], DeviceLinkState.connected);
  });

  test('a drop ends the session stream', () async {
    await service.connect(_id, ApiDeviceType.dragy);
    bool ended = false;
    service
        .gpsFixes(_id, ApiDeviceType.dragy)
        .listen((_) {}, onDone: () => ended = true, onError: (_) {});
    await pumpEventQueue();

    backend.connections['plat-1']!.drop();
    await pumpEventQueue();

    expect(ended, isTrue);
    expect(service.currentLinkStates[_id], isNot(DeviceLinkState.connected));
  });

  test('a RaceBox Micro reports no charge: its byte is a voltage', () async {
    const DiscoveredDevice micro = DiscoveredDevice(
      platformId: 'plat-3',
      name: 'RaceBox Micro 3241059358',
      rssi: -40,
      type: ApiDeviceType.raceBoxMini,
    );
    await service.verify(micro);
    // One RaceBox data message: 80 bytes, battery byte 0x84.
    final List<int> body = <int>[0xFF, 0x01, 80, 0, ...List<int>.filled(80, 0)];
    body[4 + 67] = 0x84;
    int a = 0;
    int b = 0;
    for (final int byte in body) {
      a = (a + byte) & 0xFF;
      b = (b + a) & 0xFF;
    }
    backend.connections['plat-3']!.emit(<int>[0xB5, 0x62, ...body, a, b]);
    await pumpEventQueue();

    expect(service.currentGpsSignals, contains('RACEBOX-3241059358'));
    expect(service.currentBatteryLevels, isEmpty);
  });
}
