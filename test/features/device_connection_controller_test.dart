import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/devices/application/device_connection_controller.dart';
import 'package:orion/features/devices/application/manual_disconnects.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';

import '../support/fake_bluetooth_service.dart';

/// A container with the local pairing mirror already seeded, which is what the
/// launch sweep reads. Deliberately not the devices endpoint: the sweep has to
/// work in a paddock with no signal, and a test that stubbed HTTP would prove
/// the opposite of what matters.
ProviderContainer _container({
  required FakeBluetoothService bluetooth,
  String? raceBox,
  String? adapter,
}) {
  final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
  if (raceBox != null) prefs.setString(pairedRaceBoxKey, raceBox);
  if (adapter != null) prefs.setString(pairedObdAdapterKey, adapter);

  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      keyValueStoreProvider.overrideWithValue(prefs),
    ],
  );
  addTearDown(container.dispose);

  // Held the way the shell holds it. `container.read` alone leaves an
  // autoDispose provider with no listener, so it is torn down partway through
  // the sweep and the state it wrote goes with it — which is a fact about the
  // test, not about the app.
  container.listen<Map<String, DeviceConnectAttempt>>(
    deviceConnectionControllerProvider,
    (
      Map<String, DeviceConnectAttempt>? previous,
      Map<String, DeviceConnectAttempt> next,
    ) {},
    fireImmediately: true,
  );
  return container;
}

void main() {
  test('the sweep fires on first build, with nobody asking it to', () async {
    // The launch behaviour itself: the shell watches this provider and that is
    // the whole trigger. A sweep that only ran when something called it would
    // mean the RaceBox connects if — and only if — the driver went looking.
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = _container(
      bluetooth: bluetooth,
      raceBox: 'RACEBOX-123',
      adapter: 'AA:BB:CC:DD:EE:FF',
    );

    await pumpEventQueue();

    expect(
      bluetooth.connectRequests,
      <({String hardwareId, ApiDeviceType type})>[
        (hardwareId: 'RACEBOX-123', type: ApiDeviceType.raceBoxMini),
        (hardwareId: 'AA:BB:CC:DD:EE:FF', type: ApiDeviceType.veepeak),
      ],
    );
    // Both landed, and neither is still marked in flight.
    final Map<String, DeviceConnectAttempt> attempts = container.read(
      deviceConnectionControllerProvider,
    );
    expect(attempts.keys, <String>['RACEBOX-123', 'AA:BB:CC:DD:EE:FF']);
    expect(
      attempts.values.every(
        (DeviceConnectAttempt a) => !a.inProgress && a.failure == null,
      ),
      isTrue,
    );
  });

  test(
    'the sweep skips connecting entirely when Bluetooth is not ready',
    () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService(
        availabilityResult: BluetoothAvailability.adapterOff,
      );
      final ProviderContainer container = _container(
        bluetooth: bluetooth,
        raceBox: 'RACEBOX-123',
      );

      await pumpEventQueue();

      expect(bluetooth.connectRequests, isEmpty);
      // Not recorded as a failure either — a quiet sweep with the radio off
      // is not an error a driver asked about.
      expect(container.read(deviceConnectionControllerProvider), isEmpty);
    },
  );

  test('nothing paired means nothing is scanned for', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = _container(bluetooth: bluetooth);

    await pumpEventQueue();

    expect(bluetooth.connectRequests, isEmpty);
    expect(container.read(deviceConnectionControllerProvider), isEmpty);
  });

  test('a device that will not answer is recorded, not thrown', () async {
    // The whole point of the quiet sweep: a driver opening the app at home,
    // nowhere near the car, must not be handed a failure. It is recorded so
    // the detail screen can explain it, and nothing else reads it.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectFailures['RACEBOX-123'] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );
    final ProviderContainer container = _container(
      bluetooth: bluetooth,
      raceBox: 'RACEBOX-123',
    );

    await pumpEventQueue();

    final DeviceConnectAttempt attempt = container.read(
      deviceConnectionControllerProvider,
    )['RACEBOX-123']!;
    expect(attempt.inProgress, isFalse);
    expect(attempt.failure, isA<BluetoothFailure>());
    expect(
      (attempt.failure! as BluetoothFailure).reason,
      BluetoothFailureReason.deviceNotFound,
    );
  });

  test('a successful retry clears the previous failure', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectFailures['RACEBOX-123'] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );
    final ProviderContainer container = _container(bluetooth: bluetooth);
    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );

    await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);
    expect(
      container
          .read(deviceConnectionControllerProvider)['RACEBOX-123']!
          .failure,
      isNotNull,
    );

    bluetooth.connectFailures.remove('RACEBOX-123');
    await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);

    expect(
      container
          .read(deviceConnectionControllerProvider)['RACEBOX-123']!
          .failure,
      isNull,
    );
  });

  test('a second attempt while one is running is ignored', () async {
    // Two discoveries in flight cancel each other — the platform scan is a
    // singleton — so an impatient second tap must not become a second scan.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectGate = Completer<void>();
    final ProviderContainer container = _container(bluetooth: bluetooth);
    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );

    final Future<bool> first = controller.connect(
      'RACEBOX-123',
      ApiDeviceType.raceBoxMini,
    );
    final bool second = await controller.connect(
      'RACEBOX-123',
      ApiDeviceType.raceBoxMini,
    );

    expect(second, isFalse);
    expect(bluetooth.connectRequests, hasLength(1));

    bluetooth.connectGate!.complete();
    expect(await first, isTrue);
  });

  test(
    'disconnect drops the link without touching the attempt record',
    () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService();
      final ProviderContainer container = _container(bluetooth: bluetooth);
      final DeviceConnectionController controller = container.read(
        deviceConnectionControllerProvider.notifier,
      );

      await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);
      await controller.disconnect('RACEBOX-123');

      expect(bluetooth.disconnected, <String>['RACEBOX-123']);
      expect(
        container
            .read(deviceConnectionControllerProvider)['RACEBOX-123']!
            .failure,
        isNull,
      );
    },
  );

  test('a device the driver disconnected is left alone by the sweep', () async {
    // The complaint this exists for: Disconnect dropped the link and the very
    // next sweep opened it again, so the button appeared to do nothing.
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = _container(
      bluetooth: bluetooth,
      raceBox: 'RACEBOX-123',
      adapter: 'AA:BB:CC:DD:EE:FF',
    );
    await pumpEventQueue();

    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );
    await controller.disconnect('RACEBOX-123');
    bluetooth.connectRequests.clear();

    await controller.reconnectRemembered();

    // The adapter is not what was disconnected, and is reached as usual — the
    // hold is per device, not a switch that stops the sweep.
    expect(
      bluetooth.connectRequests,
      <({String hardwareId, ApiDeviceType type})>[
        (hardwareId: 'AA:BB:CC:DD:EE:FF', type: ApiDeviceType.veepeak),
      ],
    );
    expect(container.read(manualDisconnectsProvider), <String>{'RACEBOX-123'});
  });

  test('asking to connect again takes the hold off', () async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = _container(
      bluetooth: bluetooth,
      raceBox: 'RACEBOX-123',
    );
    await pumpEventQueue();

    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );
    await controller.disconnect('RACEBOX-123');
    await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);
    bluetooth.connectRequests.clear();

    expect(container.read(manualDisconnectsProvider), isEmpty);

    await controller.reconnectRemembered();
    expect(bluetooth.connectRequests, hasLength(1));
  });

  test('unpairing takes the hold off with everything else', () async {
    // A standing "leave it alone" outliving the device it was about would
    // silently refuse to connect the next device to claim the identifier.
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    final ProviderContainer container = _container(bluetooth: bluetooth);
    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );

    await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);
    await controller.disconnect('RACEBOX-123');
    controller.forget('RACEBOX-123');

    expect(container.read(manualDisconnectsProvider), isEmpty);
  });

  test('unpairing forgets what we knew about the device', () async {
    // A stale "couldn't find it" outliving its device would reappear against
    // whatever next claims the identifier.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectFailures['RACEBOX-123'] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );
    final ProviderContainer container = _container(bluetooth: bluetooth);
    final DeviceConnectionController controller = container.read(
      deviceConnectionControllerProvider.notifier,
    );

    await controller.connect('RACEBOX-123', ApiDeviceType.raceBoxMini);
    controller.forget('RACEBOX-123');

    expect(
      container.read(deviceConnectionControllerProvider),
      isNot(contains('RACEBOX-123')),
    );
  });

  group('an adapter that drops', () {
    const String adapter = 'AA:BB:CC:DD:EE:FF';
    late FakeBluetoothService bluetooth;
    late ProviderContainer container;

    // `forget` on the fake drops the link without the driver's hold.
    void drop(FakeAsync async) {
      unawaited(bluetooth.forget(adapter));
      async.flushMicrotasks();
    }

    void run(void Function(FakeAsync async) body) => fakeAsync((
      FakeAsync async,
    ) {
      bluetooth = FakeBluetoothService();
      container = _container(bluetooth: bluetooth, adapter: adapter);
      async.flushMicrotasks();
      expect(bluetooth.currentLinkStates[adapter], DeviceLinkState.connected);
      bluetooth.connectRequests.clear();
      body(async);
    });

    test('is reopened without anyone asking', () {
      run((FakeAsync async) {
        drop(async);
        async.elapse(const Duration(seconds: 2));

        expect(bluetooth.currentLinkStates[adapter], DeviceLinkState.connected);
        expect(bluetooth.connectRequests, hasLength(1));
      });
    });

    test('is tried a few times, then left', () {
      run((FakeAsync async) {
        bluetooth.connectFailures[adapter] = const BluetoothFailure(
          BluetoothFailureReason.deviceNotFound,
        );
        drop(async);
        async.elapse(const Duration(hours: 1));

        expect(
          bluetooth.connectRequests,
          hasLength(DeviceConnectionController.reopenDelays.length),
        );
      });
    });

    test('is left alone when the driver disconnected it', () {
      run((FakeAsync async) {
        unawaited(
          container
              .read(deviceConnectionControllerProvider.notifier)
              .disconnect(adapter),
        );
        async.elapse(const Duration(hours: 1));

        expect(bluetooth.connectRequests, isEmpty);
      });
    });
  });
}
