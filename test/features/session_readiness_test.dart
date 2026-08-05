import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';

import '../support/fake_track_store.dart';

SessionReadiness _resolve({
  String? raceBoxId,
  String? obdId,
  Map<String, DeviceLinkState> links = const <String, DeviceLinkState>{},
  Map<String, DeviceBattery> batteries = const <String, DeviceBattery>{},
  bool hasLocationAccess = true,
}) {
  return resolveReadiness(
    raceBoxId: raceBoxId,
    obdId: obdId,
    links: links,
    batteries: batteries,
    hasLocationAccess: hasLocationAccess,
  );
}

void main() {
  group('GPS slot', () {
    test('a connected RaceBox is ready, and carries its charge', () {
      final SessionReadiness readiness = _resolve(
        raceBoxId: 'rb-1',
        links: const <String, DeviceLinkState>{
          'rb-1': DeviceLinkState.connected,
        },
        batteries: const <String, DeviceBattery>{
          'rb-1': DeviceBattery(percent: 87, isCharging: false),
        },
      );

      expect(readiness.gps.state, ReadySlotState.ready);
      expect(readiness.gps.hardwareId, 'rb-1');
      expect(readiness.gps.battery?.percent, 87);
      expect(readiness.gps.type, ApiDeviceType.raceBoxMini);
    });

    test('a RaceBox mid-handshake is connecting', () {
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connecting,
          },
        ).gps.state,
        ReadySlotState.connecting,
      );
    });

    test('a paired RaceBox we cannot reach is missing, not degraded', () {
      // Paired hardware that is off or out of range is a fault to fix, not a
      // fallback to accept — the driver brought it and expects it used.
      expect(_resolve(raceBoxId: 'rb-1').gps.state, ReadySlotState.missing);
    });

    test('no RaceBox at all is degraded — the phone can still do this', () {
      final ReadySlot gps = _resolve().gps;
      expect(gps.state, ReadySlotState.degraded);
      expect(gps.isPaired, isFalse);
    });

    test('an empty stored id counts as unpaired', () {
      expect(_resolve(raceBoxId: '').gps.state, ReadySlotState.degraded);
    });

    test('no location access outranks everything, even a live RaceBox', () {
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connected,
          },
          hasLocationAccess: false,
        ).gps.state,
        ReadySlotState.missing,
      );
    });
  });

  group('vehicle slot', () {
    test('a connected adapter is ready', () {
      final ReadySlot vehicle = _resolve(
        obdId: 'obd-1',
        links: const <String, DeviceLinkState>{
          'obd-1': DeviceLinkState.connected,
        },
      ).vehicle;

      expect(vehicle.state, ReadySlotState.ready);
      expect(vehicle.type, ApiDeviceType.veepeak);
    });

    test('no adapter is missing, never degraded — there is no fallback', () {
      final ReadySlot vehicle = _resolve().vehicle;
      expect(vehicle.state, ReadySlotState.missing);
      expect(vehicle.isPaired, isFalse);
    });

    test('location access does not touch the vehicle slot', () {
      expect(
        _resolve(
          obdId: 'obd-1',
          links: const <String, DeviceLinkState>{
            'obd-1': DeviceLinkState.connected,
          },
          hasLocationAccess: false,
        ).vehicle.state,
        ReadySlotState.ready,
      );
    });
  });

  group('the whole picture', () {
    test('both connected is fully ready and lists nothing', () {
      final SessionReadiness readiness = _resolve(
        raceBoxId: 'rb-1',
        obdId: 'obd-1',
        links: const <String, DeviceLinkState>{
          'rb-1': DeviceLinkState.connected,
          'obd-1': DeviceLinkState.connected,
        },
      );

      expect(readiness.isFullyReady, isTrue);
      expect(readiness.notReady, isEmpty);
    });

    test('a bare phone lists both slots, GPS first', () {
      final SessionReadiness readiness = _resolve();
      expect(readiness.isFullyReady, isFalse);
      expect(
        readiness.notReady.map((ReadySlot slot) => slot.kind).toList(),
        <ReadySlotKind>[ReadySlotKind.gps, ReadySlotKind.vehicle],
      );
    });

    test('connecting is not ready — it has not answered yet', () {
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          obdId: 'obd-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connected,
            'obd-1': DeviceLinkState.connecting,
          },
        ).isFullyReady,
        isFalse,
      );
    });

    test('identical inputs compare equal, so the screen does not rebuild', () {
      expect(_resolve(), _resolve());
      expect(_resolve().hashCode, _resolve().hashCode);
    });
  });

  group('the provider, not just the rules', () {
    test('a RaceBox paired mid-run reaches the screen without a restart', () {
      // The regression this exists for: [KeyValueStore] is mutated in place, so
      // reading it directly left the readiness provider with a cached "no
      // RaceBox" that survived the pairing. Pairing writes the key and
      // invalidates `pairedRaceBoxProvider`; this asserts the second half
      // actually moves the answer.
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          keyValueStoreProvider.overrideWithValue(store),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          gpsPreviewProvider.overrideWith(
            (Ref ref) => const Stream<PositionFix>.empty(),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.degraded,
      );

      store.setString(pairedRaceBoxKey, 'rb-1');
      container.invalidate(pairedRaceBoxProvider);

      final ReadySlot gps = container.read(sessionReadinessProvider).gps;
      expect(gps.hardwareId, 'rb-1');
      // Paired but not yet answering — the honest state, and no longer the
      // "Phone GPS" that sent a driver off to pair a device they already own.
      expect(gps.state, ReadySlotState.missing);
    });
  });
}
