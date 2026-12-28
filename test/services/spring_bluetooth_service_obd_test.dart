import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:orion/services/obd/obd_channel.dart';
import 'package:orion/services/obd/obd_snapshot.dart';
import 'package:racebox_ble/racebox_ble.dart';

import '../support/fake_ble_backend.dart';

/// The paired adapter, as a scan reports it. A Veepeak is matched on the id
/// the driver paired rather than on its name — nothing in the name is unique.
const BleDevice _adapter = BleDevice(
  id: 'AA:BB:CC:DD:EE:FF',
  name: 'VEEPEAK',
  rssi: -55,
  serviceUuids: <String>['fff0'],
);

const String _adapterId = 'AA:BB:CC:DD:EE:FF';

/// One channel, so a poller runs to completion in three `NO DATA` replies.
const List<ObdChannel> _channels = <ObdChannel>[
  ObdChannel(
    name: 'Engine RPM',
    unit: 'rpm',
    mode: 1,
    pidHex: '0C',
    byteCount: 2,
    scale: 0.25,
  ),
];

FakeBleBackend _backendWithAdapter() {
  final FakeBleBackend backend = FakeBleBackend(devices: <BleDevice>[_adapter]);
  backend.connections[_adapterId] = FakeBleConnection(deviceId: _adapterId)
    ..answersAsElm327 = true;
  return backend;
}

void main() {
  test('oil temperature is the standard request, for every car', () {
    // A BRZ refused the manufacturer request, 2101, and answered this one.
    final SpringBluetoothService service = SpringBluetoothService(
      FakeBleBackend(),
    );
    addTearDown(service.dispose);

    final ObdChannel oil = service.standardObdChannels.singleWhere(
      (ObdChannel c) => c.name == 'Engine Oil Temperature',
    );
    expect(oil.requestHex, '015C');
    expect(oil.offset, -40);
    expect(oil.header, isNull);
    expect(oil.minInterval, const Duration(seconds: 5));
    expect(service.vehicleObdChannels, isEmpty);
  });

  group('SpringBluetoothService.obdReadings', () {
    test('rides the standby link instead of dropping it', () async {
      // The bug this exists for: pressing Start disconnected the adapter the
      // devices screen had just shown as connected, because the OBD stream
      // began by releasing the standby link and scanning for the device all
      // over again.
      final FakeBleBackend backend = _backendWithAdapter();
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      await service.connect(_adapterId, ApiDeviceType.veepeak);
      expect(
        service.currentLinkStates[_adapterId],
        DeviceLinkState.connected,
        reason: 'the standby link is what a session should be riding',
      );

      final StreamSubscription<ObdSnapshot> session = service
          .obdReadings(_adapterId, _channels)
          .listen((_) {});
      addTearDown(session.cancel);
      await pumpEventQueue();

      expect(
        service.currentLinkStates[_adapterId],
        DeviceLinkState.connected,
        reason: 'starting a session must not disconnect the adapter',
      );
      expect(
        backend.scanCount,
        1,
        reason: 'the standby link was already open; nothing to scan for',
      );
      expect(backend.connectCount, 1);
      expect(
        backend.connections[_adapterId]!.currentState,
        BleConnectionState.connected,
      );
    });

    test('leaves the adapter connected when the session ends', () async {
      // The other half, and the one that made it permanent: the stream's
      // teardown used to disconnect the link and clear the link state, and
      // nothing re-sweeps afterwards — the reconnect sweep runs once, from
      // the controller's build.
      final FakeBleBackend backend = _backendWithAdapter();
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      await service.connect(_adapterId, ApiDeviceType.veepeak);

      final StreamSubscription<ObdSnapshot> session = service
          .obdReadings(_adapterId, _channels)
          .listen((_) {});
      await pumpEventQueue();
      await session.cancel();
      await pumpEventQueue();

      expect(
        service.currentLinkStates[_adapterId],
        DeviceLinkState.connected,
        reason: 'ending a session hands the link back to standby',
      );
      expect(
        backend.connections[_adapterId]!.currentState,
        BleConnectionState.connected,
      );
    });

    test('opens a standby link when there is none, and keeps it', () async {
      // A driver who starts a session without ever visiting the devices
      // screen. Whatever the stream opens has to *become* the standby link,
      // or the next connect finds nothing registered and races a second one
      // at the same peripheral.
      final FakeBleBackend backend = _backendWithAdapter();
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final StreamSubscription<ObdSnapshot> session = service
          .obdReadings(_adapterId, _channels)
          .listen((_) {});
      await pumpEventQueue();
      await session.cancel();
      await pumpEventQueue();

      expect(service.currentLinkStates[_adapterId], DeviceLinkState.connected);
      expect(backend.scanCount, 1);

      // The proof that it registered: a later connect reuses it rather than
      // scanning again.
      await service.connect(_adapterId, ApiDeviceType.veepeak);
      expect(backend.scanCount, 1);
      expect(backend.connectCount, 1);
    });

    test('ending a session stops polling a car that only refuses', () async {
      final FakeBleBackend backend = _backendWithAdapter();
      final FakeBleConnection adapter = backend.connections[_adapterId]!
        // Through setup, leaving the first PID in flight.
        ..answersBeforeSilence = 5;
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final StreamSubscription<ObdSnapshot> session = service
          .obdReadings(_adapterId, _channels)
          .listen((_) {});
      await pumpEventQueue();
      expect(adapter.written, hasLength(6));

      final Future<void> cancelled = session.cancel();
      adapter.emit('NO DATA\r\r>'.codeUnits);
      await cancelled.timeout(const Duration(seconds: 1));

      expect(adapter.written, hasLength(6));
    });

    test('ending a session during setup never starts polling', () async {
      final FakeBleBackend backend = _backendWithAdapter();
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      await service.obdReadings(_adapterId, _channels).listen((_) {}).cancel();
      await pumpEventQueue();

      expect(
        backend.connections[_adapterId]!.written.map(String.fromCharCodes),
        everyElement(startsWith('AT')),
      );
    });

    test('an adapter that stops answering mid-poll ends the stream', () async {
      final FakeBleBackend backend = _backendWithAdapter();
      // Through the five setup commands, then nothing for the first PID.
      backend.connections[_adapterId]!.answersBeforeSilence = 5;
      final SpringBluetoothService service = SpringBluetoothService(
        backend,
        obdInitTimeout: const Duration(milliseconds: 20),
      );
      addTearDown(service.dispose);

      await expectLater(
        service.obdReadings(_adapterId, _channels).toList(),
        throwsA(isA<TimeoutException>()),
      );
    });

    test(
      'a silent adapter gives up rather than sitting on connecting',
      () async {
        // An adapter that answers the connect and then never returns a `>`
        // prompt leaves the AT init waiting on a response that is not coming.
        // Unbounded, that is a vehicle tile reading "Connecting" for the rest
        // of the session.
        final FakeBleBackend backend = FakeBleBackend(
          devices: <BleDevice>[_adapter],
        );
        // answersAsElm327 left off: the link opens, the adapter says nothing.
        backend.connections[_adapterId] = FakeBleConnection(
          deviceId: _adapterId,
        );
        final SpringBluetoothService service = SpringBluetoothService(
          backend,
          obdInitTimeout: const Duration(milliseconds: 20),
        );
        addTearDown(service.dispose);

        await expectLater(
          service.obdReadings(_adapterId, _channels).toList(),
          throwsA(isA<TimeoutException>()),
        );
      },
    );
  });

  test('an extra shares a request on CAN and is left out elsewhere', () async {
    for (final (String protocol, bool shares) in <(String, bool)>[
      ('A6', true),
      ('A3', false),
    ]) {
      final FakeBleBackend backend = _backendWithAdapter();
      final FakeBleConnection adapter = backend.connections[_adapterId]!
        ..elm327Replies = <String, String>{
          'ATDPN': protocol,
          '010C': '41 0C 1A F8',
          '0149': '41 49 FF',
          '010C49': '41 0C 1A F8 49 FF',
        };
      final SpringBluetoothService service = SpringBluetoothService(backend);
      addTearDown(service.dispose);

      final List<ObdSnapshot> snapshots = await service
          .obdReadings(_adapterId, <ObdChannel>[
            ..._channels,
            service.standardObdChannels.singleWhere(
              (ObdChannel c) => c.pidHex == '49',
            ),
          ])
          .take(8)
          .toList();

      expect(snapshots.last.values, <String, double>{
        'Engine RPM': 1726,
        if (shares) 'Accelerator Pedal (%)': 100,
      });
      expect(snapshots.last.skipped, <String>[
        if (!shares) 'Accelerator Pedal (%)',
      ]);
      expect(
        adapter.written.map((List<int> b) => String.fromCharCodes(b).trim()),
        shares ? contains('010C49') : isNot(contains('0149')),
      );
    }
  });

  test('only a DauntlessOBD is sent its own commands, once set up', () async {
    for (final (String name, bool expected) in <(String, bool)>[
      ('DauntlessOBD_1A2B3C', true),
      ('VEEPEAK', false),
    ]) {
      final FakeBleConnection connection = FakeBleConnection(
        deviceId: _adapterId,
      )..answersAsElm327 = true;
      final SpringBluetoothService service = SpringBluetoothService(
        FakeBleBackend(
          devices: <BleDevice>[
            BleDevice(id: _adapterId, name: name, rssi: -55),
          ],
        )..connections[_adapterId] = connection,
      );
      addTearDown(service.dispose);

      await service.obdReadings(_adapterId, _channels).drain<void>();

      final List<String> sent = connection.written
          .map((List<int> bytes) => String.fromCharCodes(bytes).trim())
          .toList();
      expect(
        sent.where((String c) => c.startsWith('DD')),
        expected ? <String>['DD LEFAST 1', 'DD ACCEL T 1'] : isEmpty,
        reason: name,
      );
      if (expected) {
        expect(sent.indexOf('DD LEFAST 1'), greaterThan(sent.indexOf('ATZ')));
      }
    }
  });
}
