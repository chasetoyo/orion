import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';

const PairedGpsDevice _dragy = PairedGpsDevice(
  hardwareId: 'DRAGY-123456',
  type: ApiDeviceType.dragy,
  name: 'DRG70-123456',
);

void main() {
  test('round-trips, and forgets', () async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await rememberPairedGpsDevice(store, _dragy);
    expect(readPairedGpsDevice(store), _dragy);

    await rememberPairedGpsDevice(store, null);
    expect(readPairedGpsDevice(store), isNull);
  });

  test('a RaceBox paired by an older build is still paired', () async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await store.setString(pairedRaceBoxKey, 'RACEBOX-1');
    expect(
      readPairedGpsDevice(store),
      const PairedGpsDevice(
        hardwareId: 'RACEBOX-1',
        type: ApiDeviceType.raceBoxMini,
      ),
    );

    // And cannot come back once something has replaced it.
    await rememberPairedGpsDevice(store, _dragy);
    await rememberPairedGpsDevice(store, null);
    expect(readPairedGpsDevice(store), isNull);
  });

  test('a value that cannot be read is no device, not a crash', () async {
    for (final String bad in <String>['', '{', '[]', '{"hardware_id":1}']) {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      await store.setString(pairedGpsDeviceKey, bad);
      expect(readPairedGpsDevice(store), isNull, reason: bad);
    }
  });
}
