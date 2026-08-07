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

    test('connect recognises a link the RaceBox feed already settled into, and '
        'does not scan for a second one', () async {
      // The order that actually produced the bug: the lap timer's
      // readiness tile opens its own connection via raceBoxFixes() long
      // before anyone visits the devices screen, and that attempt finishes
      // completely — settled, not racing — before connect() ever runs. The
      // in-flight join in connect() only recognises a RaceBox someone else
      // is *currently* reaching; it had nothing to say about one that
      // already finished. Without this, connect() found no standby, saw no
      // attempt to join, and scanned for the same peripheral again — a
      // second connection that won the one notification stream a RaceBox
      // hands out and left the feed hearing nothing further, which is why
      // the readiness tile froze on whatever fix had already arrived.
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

      final StreamSubscription<PositionFix> sub = service
          .raceBoxFixes('RACEBOX-3241059358')
          .listen((_) {});
      // Lets the feed's own scan+connect run all the way to settled,
      // rather than leaving it in flight for connect() to join.
      await pumpEventQueue();
      expect(backend.scanCount, 1);

      final Result<void> result = await service.connect(
        'RACEBOX-3241059358',
        ApiDeviceType.raceBoxMini,
      );

      expect(result, isA<Ok<void>>());
      expect(
        backend.scanCount,
        1,
        reason:
            'a settled feed connection is the standby now; connect() must '
            'not open a second one',
      );

      await sub.cancel();
    });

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
