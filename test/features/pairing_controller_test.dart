import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/features/devices/application/pairing_controller.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

const DiscoveredDevice adapter = DiscoveredDevice(
  platformId: 'aa:bb:cc:dd:ee:ff',
  name: 'OBDII',
  rssi: -55,
  type: ApiDeviceType.veepeak,
);

Map<String, Object?> createdDeviceJson() => <String, Object?>{
  'id': 'device-1',
  'user_id': 'user-1',
  'device_type': 2,
  'device_name': 'OBDII',
  'mac_address': 'AA:BB:CC:DD:EE:FF',
};

({ProviderContainer container, ScriptedHttpService http}) makeContainer({
  required List<Object?> script,
  required FakeBluetoothService bluetooth,
  ApiDeviceType keepAlive = ApiDeviceType.veepeak,
}) {
  final ScriptedHttpService http = ScriptedHttpService(script);
  final ProviderContainer container =
      ProviderContainer(
          overrides: <Override>[
            httpServiceProvider.overrideWithValue(http),
            bluetoothServiceProvider.overrideWithValue(bluetooth),
          ],
        )
        // The controller is auto-dispose, so a bare `read` lets it be torn down
        // the moment the test awaits anything — taking the scan subscription,
        // and the state it just built, with it. A listener is what keeps it
        // alive, exactly as the screen's `watch` does.
        ..listen<PairingState>(
          pairingControllerProvider(keepAlive),
          (PairingState? previous, PairingState next) {},
        );
  addTearDown(container.dispose);
  return (container: container, http: http);
}

void main() {
  test('scanning lists candidates strongest signal first', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[
        adapter,
        const DiscoveredDevice(
          platformId: '11:22:33:44:55:66',
          name: 'Closer',
          rssi: -30,
          type: ApiDeviceType.veepeak,
        ),
      ],
    );
    final container = makeContainer(
      script: <Object?>[],
      bluetooth: bluetooth,
    ).container;

    await container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .start();
    await _settle();

    final PairingState state = container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.found.map((DiscoveredDevice d) => d.name), <String>[
      'Closer',
      'OBDII',
    ]);
  });

  test('parks in blocked when Bluetooth permission is refused', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      availabilityResult: BluetoothAvailability.denied,
    );
    final container = makeContainer(
      script: <Object?>[],
      bluetooth: bluetooth,
    ).container;

    await container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .start();

    final PairingState state = container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.stage, PairingStage.blocked);
    expect(state.availability, BluetoothAvailability.denied);
    expect(
      bluetooth.scanCount,
      isZero,
      reason: 'must not scan without permission',
    );
  });

  // The invariant the pairing flow exists to hold.
  test('a device that fails verification is never registered', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[adapter],
    )..verifyResult = (_) => verifyRefused;
    final result = makeContainer(
      // Empty script: any POST attempt would throw rather than pass quietly.
      script: <Object?>[],
      bluetooth: bluetooth,
    );

    await result.container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .pair(adapter);

    final PairingState state = result.container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(result.http.writes, isEmpty);
    expect(state.paired, isNull);
    expect(state.stage, PairingStage.idle);
    expect(state.failure, isA<BluetoothFailure>());
  });

  test('a verified device is registered and reported as paired', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[adapter],
    );
    final result = makeContainer(
      script: <Object?>[createdDeviceJson()],
      bluetooth: bluetooth,
    );

    await result.container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .pair(adapter);

    final PairingState state = result.container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.stage, PairingStage.paired);
    expect(state.paired?.id, 'device-1');
    // The identifier sent is the resolved hardware id, not the raw platform
    // handle in whatever case the scan reported it.
    expect(
      (result.http.writes.single.body! as Map<String, Object?>)['mac_address'],
      'AA:BB:CC:DD:EE:FF',
    );
  });

  test('drops the verify link when registration is refused', () async {
    // Otherwise a device the account does not hold would keep showing a
    // connected pill, and the radio would stay busy.
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[adapter],
    );
    final result = makeContainer(
      script: <Object?>[const ServerFailure(statusCode: 409)],
      bluetooth: bluetooth,
    );

    await result.container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .pair(adapter);

    final PairingState state = result.container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.paired, isNull);
    // A 409 on this route is always one of the two conflicts, mapped at the
    // API boundary so the screen shows copy that names which.
    expect(state.failure, isA<DeviceConflictFailure>());
    expect(bluetooth.disconnected, <String>['AA:BB:CC:DD:EE:FF']);
  });

  test('a type conflict says so rather than shrugging', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[adapter],
    );
    final result = makeContainer(
      script: <Object?>[
        const ServerFailure(
          statusCode: 409,
          serverMessage: 'device type already paired',
        ),
      ],
      bluetooth: bluetooth,
    );

    await result.container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .pair(adapter);

    final PairingState state = result.container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    // The client gate normally stops this reaching the server at all, but
    // another phone can pair between this one's last list fetch and its POST.
    expect(
      (state.failure! as DeviceConflictFailure).reason,
      DeviceConflictReason.typeAlreadyPaired,
    );
    expect(bluetooth.disconnected, <String>['AA:BB:CC:DD:EE:FF']);
  });

  test('requestPermission scans once the prompt is granted', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      availabilityResult: BluetoothAvailability.denied,
      scanResults: <DiscoveredDevice>[adapter],
    )..requestResult = BluetoothAvailability.ready;
    final container = makeContainer(
      script: <Object?>[],
      bluetooth: bluetooth,
    ).container;
    final PairingController controller = container.read(
      pairingControllerProvider(ApiDeviceType.veepeak).notifier,
    );

    await controller.start();
    expect(
      container.read(pairingControllerProvider(ApiDeviceType.veepeak)).stage,
      PairingStage.blocked,
    );

    await controller.requestPermission();
    await _settle();

    final PairingState state = container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.found, hasLength(1));
    expect(bluetooth.scanCount, 1);
  });

  test('a scan for one family ignores devices of another', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[
        adapter,
        const DiscoveredDevice(
          platformId: 'racebox-1',
          name: 'RaceBox Mini 3241059358',
          rssi: -40,
          type: ApiDeviceType.raceBoxMini,
        ),
      ],
    );
    final container = makeContainer(
      script: <Object?>[],
      bluetooth: bluetooth,
    ).container;

    await container
        .read(pairingControllerProvider(ApiDeviceType.veepeak).notifier)
        .start();
    await _settle();

    final PairingState state = container.read(
      pairingControllerProvider(ApiDeviceType.veepeak),
    );
    expect(state.found.single.type, ApiDeviceType.veepeak);
  });
  test('a RaceBox is pairable, identified by its advertised serial', () async {
    // The rung of the identity ladder that survives the iOS/Android split: a
    // serial the device published resolves the same on both platforms, unlike
    // a MAC or a CoreBluetooth UUID.
    const DiscoveredDevice raceBox = DiscoveredDevice(
      platformId: 'AA:11:22:33:44:55',
      name: 'RaceBox Mini 3241059358',
      rssi: -45,
      type: ApiDeviceType.raceBoxMini,
    );
    final FakeBluetoothService bluetooth =
        FakeBluetoothService(scanResults: <DiscoveredDevice>[raceBox])
          ..verifyResult = (DiscoveredDevice device) => Ok<VerifiedDevice>(
            VerifiedDevice(
              platformId: device.platformId,
              hardwareId: 'RACEBOX-3241059358',
              name: device.displayName,
              type: device.type,
              identitySource: DeviceIdentitySource.deviceReported,
            ),
          );

    final result = makeContainer(
      script: <Object?>[
        <String, Object?>{
          'id': 'device-2',
          'user_id': 'user-1',
          'device_type': 1,
          'device_name': 'RaceBox Mini 3241059358',
          'mac_address': 'RACEBOX-3241059358',
        },
      ],
      bluetooth: bluetooth,
      keepAlive: ApiDeviceType.raceBoxMini,
    );

    await result.container
        .read(pairingControllerProvider(ApiDeviceType.raceBoxMini).notifier)
        .pair(raceBox);

    final PairingState state = result.container.read(
      pairingControllerProvider(ApiDeviceType.raceBoxMini),
    );
    expect(state.stage, PairingStage.paired);
    expect(
      (result.http.writes.single.body! as Map<String, Object?>)['mac_address'],
      'RACEBOX-3241059358',
    );
    expect(state.paired?.deviceType, ApiDeviceType.raceBoxMini);
  });
}

/// Lets the scan stream deliver. `start()` returns once subscribed, not once
/// devices have arrived — the screen rebuilds progressively as they do.
Future<void> _settle() => Future<void>.delayed(Duration.zero);
