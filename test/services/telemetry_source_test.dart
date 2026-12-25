import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_track_store.dart';

PositionFix fixAt(double seconds) => PositionFix(
  position: const GeoPoint(latitude: 0, longitude: 0),
  timestamp: DateTime.utc(2026, 7, 31).add(Duration(seconds: seconds.round())),
);

void main() {
  late StreamController<PositionFix> phoneFixes;
  late InMemoryKeyValueStore prefs;
  late FakeBluetoothService bluetooth;

  setUp(() {
    phoneFixes = StreamController<PositionFix>.broadcast();
    prefs = InMemoryKeyValueStore();
    bluetooth = FakeBluetoothService();
    addTearDown(phoneFixes.close);
  });

  ProviderContainer makeContainer({
    LocationAvailability location = LocationAvailability.grantedAlways,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(prefs),
        bluetoothServiceProvider.overrideWithValue(bluetooth),
        locationServiceProvider.overrideWithValue(
          FakeLocationService(state: location, fixes: phoneFixes.stream),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('choosing a source', () {
    test('the phone, when no RaceBox is paired', () {
      expect(
        makeContainer().read(telemetrySourceProvider).kind,
        TelemetrySourceKind.phone,
      );
    });

    test('the RaceBox, once one is remembered', () async {
      await prefs.setString(pairedRaceBoxKey, 'RACEBOX-123456');

      expect(
        makeContainer().read(telemetrySourceProvider).kind,
        TelemetrySourceKind.gpsDevice,
      );
    });

    test('an empty remembered id is treated as none', () async {
      // Defensive: a half-written preference must not put the recorder into a
      // scan for a device with no name.
      await prefs.setString(pairedRaceBoxKey, '');

      expect(
        makeContainer().read(telemetrySourceProvider).kind,
        TelemetrySourceKind.phone,
      );
    });

    test('forgetting the RaceBox goes back to the phone', () async {
      await prefs.setString(pairedRaceBoxKey, 'RACEBOX-123456');
      await rememberPairedGpsDevice(prefs, null);

      expect(
        makeContainer().read(telemetrySourceProvider).kind,
        TelemetrySourceKind.phone,
      );
    });
  });

  group('readiness', () {
    test('the phone needs location permission', () async {
      final ProviderContainer container = makeContainer(
        location: LocationAvailability.denied,
      );

      expect(
        await container.read(telemetrySourceProvider).checkReady(),
        isA<PermissionFailure>(),
      );
    });

    test('a granted phone is ready', () async {
      expect(
        await makeContainer().read(telemetrySourceProvider).checkReady(),
        isNull,
      );
    });

    test('the RaceBox needs a radio, not location', () async {
      await prefs.setString(pairedRaceBoxKey, 'RACEBOX-123456');
      bluetooth.availabilityResult = BluetoothAvailability.adapterOff;
      // Location denied outright: the position comes from the logger's own
      // receiver, so this must not be what decides the answer.
      final ProviderContainer container = makeContainer(
        location: LocationAvailability.denied,
      );

      final AppFailure? failure = await container
          .read(telemetrySourceProvider)
          .checkReady();

      expect(failure, isA<BluetoothFailure>());
      expect(
        (failure! as BluetoothFailure).reason,
        BluetoothFailureReason.adapterOff,
      );
    });

    test('a ready radio is enough for the RaceBox', () async {
      await prefs.setString(pairedRaceBoxKey, 'RACEBOX-123456');
      final ProviderContainer container = makeContainer(
        location: LocationAvailability.denied,
      );

      expect(
        await container.read(telemetrySourceProvider).checkReady(),
        isNull,
      );
    });
  });

  test('the RaceBox source asks for the id that was paired', () async {
    await prefs.setString(pairedRaceBoxKey, 'RACEBOX-123456');
    bluetooth.gpsFixes_ = <PositionFix>[fixAt(1)];
    final ProviderContainer container = makeContainer();

    await container.read(telemetrySourceProvider).watch().toList();

    expect(bluetooth.gpsRequests, <({String hardwareId, ApiDeviceType type})>[
      (hardwareId: 'RACEBOX-123456', type: ApiDeviceType.raceBoxMini),
    ]);
  });
}
