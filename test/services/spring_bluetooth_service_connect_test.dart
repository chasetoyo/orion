import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:racebox_ble/racebox_ble.dart';

import '../support/fake_ble_backend.dart';

void main() {
  group('SpringBluetoothService.connect', () {
    test(
      'a link that is still alive is reused without a second scan',
      () async {
        final FakeBleBackend backend = FakeBleBackend(
          devices: <BleDevice>[
            const BleDevice(
              id: 'plat-1',
              name: 'RaceBox Mini 3241059358',
              rssi: -40,
            ),
          ],
        );
        final SpringBluetoothService service = SpringBluetoothService(backend);
        addTearDown(service.dispose);

        await service.connect('RACEBOX-3241059358', ApiDeviceType.raceBoxMini);
        final Result<void> second = await service.connect(
          'RACEBOX-3241059358',
          ApiDeviceType.raceBoxMini,
        );

        expect(second, isA<Ok<void>>());
        expect(backend.scanCount, 1);
      },
    );

    test(
      'a link the radio silently dropped is reconnected, not reported live',
      () async {
        // The sign-out/sign-in scenario: the watcher that would normally
        // notice a drop and clear the cached entry has not caught up yet.
        final FakeBleBackend backend = FakeBleBackend(
          devices: <BleDevice>[
            const BleDevice(
              id: 'plat-1',
              name: 'RaceBox Mini 3241059358',
              rssi: -40,
            ),
          ],
        );
        final SpringBluetoothService service = SpringBluetoothService(backend);
        addTearDown(service.dispose);

        await service.connect('RACEBOX-3241059358', ApiDeviceType.raceBoxMini);
        expect(backend.scanCount, 1);

        backend.connections['plat-1']!.drop();
        // Forces a fresh connection object on the next connect — proof that a
        // real reconnect happened rather than the dead one being reused.
        backend.connections.remove('plat-1');

        final Result<void> second = await service.connect(
          'RACEBOX-3241059358',
          ApiDeviceType.raceBoxMini,
        );

        expect(second, isA<Ok<void>>());
        expect(backend.scanCount, 2);
      },
    );

    test(
      'raceBoxFixes joins an in-flight connect rather than scanning again',
      () async {
        // The lap timer's readiness tile and the reconnect sweep both ask for
        // the same RaceBox at launch: the sweep calls connect(), the tile's
        // gpsPreviewProvider calls raceBoxFixes(). Before either has a
        // standby link to ride, the tile must wait for the sweep's scan
        // rather than starting a second one — the peripheral only grants one
        // central, so the loser of a race like that would come back
        // "device not found" and never retry.
        final FakeBleBackend backend = FakeBleBackend(
          devices: <BleDevice>[
            const BleDevice(
              id: 'plat-1',
              name: 'RaceBox Mini 3241059358',
              rssi: -40,
            ),
          ],
        );
        final SpringBluetoothService service = SpringBluetoothService(backend);
        addTearDown(service.dispose);

        final Future<Result<void>> connecting = service.connect(
          'RACEBOX-3241059358',
          ApiDeviceType.raceBoxMini,
        );
        final StreamSubscription<PositionFix> sub = service
            .raceBoxFixes('RACEBOX-3241059358')
            .listen((_) {});

        await connecting;
        await sub.cancel();

        expect(backend.scanCount, 1);
      },
    );
  });
}
