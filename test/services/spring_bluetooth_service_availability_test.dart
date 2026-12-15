import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:racebox_ble/racebox_ble.dart';

import '../support/fake_ble_backend.dart';

/// Reports `adapterOff` a fixed number of times before settling on
/// [settledResult] — standing in for `ble_core`'s cold-launch race, where the
/// first read or two can land on iOS's transient `unknown` state (folded into
/// `adapterOff` by the vendored backend) before `CBCentralManager` finishes
/// initialising.
class _FlakyStartupBackend extends FakeBleBackend {
  _FlakyStartupBackend({required this.flakyReads, required this.settledResult});

  final int flakyReads;
  final BleAvailability settledResult;
  int reads = 0;

  @override
  Future<BleAvailability> availability() async {
    reads++;
    return reads <= flakyReads ? BleAvailability.adapterOff : settledResult;
  }
}

void main() {
  group('SpringBluetoothService.availability', () {
    test(
      'a transient adapter-off reading on launch is retried, not trusted',
      () async {
        final _FlakyStartupBackend backend = _FlakyStartupBackend(
          flakyReads: 1,
          settledResult: BleAvailability.ready,
        );
        final SpringBluetoothService service = SpringBluetoothService(backend);
        addTearDown(service.dispose);

        final BluetoothAvailability result = await service.availability();

        expect(result, BluetoothAvailability.ready);
        expect(backend.reads, greaterThan(1));
      },
    );

    test('a radio that is genuinely off is still reported off', () async {
      final _FlakyStartupBackend backend = _FlakyStartupBackend(
        flakyReads: 10,
        settledResult: BleAvailability.ready,
      );
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final BluetoothAvailability result = await service.availability();

      // The retry is bounded — a radio that is actually off must not spin
      // forever waiting for a "ready" that is never coming.
      expect(result, BluetoothAvailability.adapterOff);
    });
  });
}
