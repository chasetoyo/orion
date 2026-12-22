import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/devices/application/manual_disconnects.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_track_store.dart';

/// A fix has arrived unless a test says otherwise: every state below "ready"
/// is about something not arriving, and spelling the quality out in each case
/// would bury which fact each test is actually pinning down.
const GpsQuality _fix = GpsQuality(accuracyM: 3, satellites: 11);

SessionReadiness _resolve({
  String? raceBoxId,
  String? obdId,
  Map<String, DeviceLinkState> links = const <String, DeviceLinkState>{},
  Map<String, DeviceBattery> batteries = const <String, DeviceBattery>{},
  LocationAvailability? location = LocationAvailability.grantedAlways,
  BluetoothAvailability? bluetooth = BluetoothAvailability.ready,
  bool usePhoneGps = false,
  GpsQuality? quality = _fix,
}) {
  return resolveReadiness(
    raceBoxId: raceBoxId,
    obdId: obdId,
    links: links,
    batteries: batteries,
    location: location,
    bluetooth: bluetooth,
    usePhoneGps: usePhoneGps,
    quality: quality,
  );
}

void main() {
  group('GPS slot', () {
    test('a connected RaceBox reporting fixes is ready, and carries its '
        'charge', () {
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
      expect(readiness.gps.usesPhone, isFalse);
    });

    test('a connected RaceBox with no fix yet is acquiring, not ready', () {
      // The whole point of the gate: a link is not a position, and the
      // difference used to be discovered on the stopwatch.
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connected,
          },
          quality: null,
        ).gps.state,
        ReadySlotState.acquiring,
      );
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

    test('a paired RaceBox we cannot reach is blocked, and says which', () {
      final ReadySlot gps = _resolve(raceBoxId: 'rb-1').gps;
      expect(gps.state, ReadySlotState.blocked);
      expect(gps.blocker, ReadyBlocker.deviceUnreachable);
    });

    test('a radio that is off outranks the link state', () {
      final ReadySlot gps = _resolve(
        raceBoxId: 'rb-1',
        bluetooth: BluetoothAvailability.adapterOff,
      ).gps;
      expect(gps.state, ReadySlotState.blocked);
      expect(gps.blocker, ReadyBlocker.bluetoothOff);
    });

    test(
      'a refused radio permission is requestable, a permanent one is not',
      () {
        expect(
          _resolve(
            raceBoxId: 'rb-1',
            bluetooth: BluetoothAvailability.denied,
          ).gps.blocker,
          ReadyBlocker.bluetoothPermission,
        );
        expect(
          _resolve(
            raceBoxId: 'rb-1',
            bluetooth: BluetoothAvailability.deniedForever,
          ).gps.blocker,
          ReadyBlocker.bluetoothSettings,
        );
      },
    );

    test('location permission is irrelevant to a RaceBox', () {
      // The position comes from the logger's own receiver, so a driver with one
      // on the dash must never be nagged about a permission they do not need.
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connected,
          },
          location: LocationAvailability.denied,
        ).gps.state,
        ReadySlotState.ready,
      );
    });

    test(
      'no RaceBox at all is the phone, and it is ready once it has a fix',
      () {
        final ReadySlot gps = _resolve().gps;
        expect(gps.state, ReadySlotState.ready);
        expect(gps.usesPhone, isTrue);
        expect(gps.isPaired, isFalse);
      },
    );

    test('the phone with no fix yet is acquiring', () {
      expect(_resolve(quality: null).gps.state, ReadySlotState.acquiring);
    });

    test('an empty stored id counts as unpaired', () {
      expect(_resolve(raceBoxId: '').gps.usesPhone, isTrue);
    });

    test('while-in-use is enough; only a missing grant blocks the phone', () {
      expect(
        _resolve(location: LocationAvailability.grantedWhileInUse).gps.blocker,
        isNull,
      );
      expect(
        _resolve(location: LocationAvailability.denied).gps.blocker,
        ReadyBlocker.locationPermission,
      );
      expect(
        _resolve(location: LocationAvailability.deniedForever).gps.blocker,
        ReadyBlocker.locationSettings,
      );
      expect(
        _resolve(location: LocationAvailability.serviceDisabled).gps.blocker,
        ReadyBlocker.locationService,
      );
    });

    test('an unresolved permission waits rather than flashing red', () {
      expect(_resolve(location: null).gps.state, ReadySlotState.connecting);
    });

    test('the phone override stands a paired RaceBox down', () {
      final ReadySlot gps = _resolve(raceBoxId: 'rb-1', usePhoneGps: true).gps;
      expect(gps.state, ReadySlotState.ready);
      expect(gps.usesPhone, isTrue);
      // Still knows which logger it is standing in for, so the screen can offer
      // it back.
      expect(gps.hardwareId, 'rb-1');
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

    test('no adapter is absent, not a fault — there is no fallback', () {
      final ReadySlot vehicle = _resolve().vehicle;
      expect(vehicle.state, ReadySlotState.absent);
      expect(vehicle.isPaired, isFalse);
    });

    test('a paired adapter that will not answer is blocked', () {
      expect(
        _resolve(obdId: 'obd-1').vehicle.blocker,
        ReadyBlocker.deviceUnreachable,
      );
    });

    test('location access does not touch the vehicle slot', () {
      expect(
        _resolve(
          obdId: 'obd-1',
          links: const <String, DeviceLinkState>{
            'obd-1': DeviceLinkState.connected,
          },
          location: LocationAvailability.denied,
        ).vehicle.state,
        ReadySlotState.ready,
      );
    });
  });

  group('the whole picture', () {
    test('GPS alone decides whether a session can start', () {
      // Engine data is not on the list and never will be: refusing to time laps
      // without an adapter would refuse to time laps for most drivers.
      expect(_resolve().canStart, isTrue);
      expect(_resolve(quality: null).canStart, isFalse);
    });

    test('a paired logger that is not covering GPS offers the handset', () {
      // The whole reason the Start button is live with a dead RaceBox: the
      // phone has a receiver in it, and this is the flag that says so.
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.disconnected,
          },
        ).canFallBackToPhone,
        isTrue,
      );
      // Still true mid-scan. A logger out of range cycles between connecting
      // and blocked every twelve seconds, and a button that greyed itself out
      // on that rhythm would be worse than one that stays live.
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connecting,
          },
        ).canFallBackToPhone,
        isTrue,
      );
      // Nothing to fall back *from*: the phone is already the source, whether
      // because nothing is paired or because the driver already said so.
      expect(_resolve().canFallBackToPhone, isFalse);
      expect(
        _resolve(raceBoxId: 'rb-1', usePhoneGps: true).canFallBackToPhone,
        isFalse,
      );
      // A logger that is doing its job is not a fallback question.
      expect(
        _resolve(
          raceBoxId: 'rb-1',
          links: const <String, DeviceLinkState>{
            'rb-1': DeviceLinkState.connected,
          },
        ).canFallBackToPhone,
        isFalse,
      );
    });

    test('a session that cannot start yet says it is still settling', () {
      expect(_resolve(quality: null).isSettling, isTrue);
      expect(
        _resolve(location: LocationAvailability.serviceDisabled).isSettling,
        isFalse,
      );
    });

    test('only hardware the driver owns is warned about', () {
      // Nothing paired: no warning, because asking someone who has never owned
      // an adapter about their adapter before every session is how a warning
      // stops being read.
      expect(_resolve().warnings, isEmpty);
      expect(
        _resolve(obdId: 'obd-1').warnings.single.kind,
        ReadySlotKind.vehicle,
      );
    });

    test('the blocked slot reported is GPS first', () {
      final SessionReadiness both = _resolve(
        raceBoxId: 'rb-1',
        obdId: 'obd-1',
        bluetooth: BluetoothAvailability.adapterOff,
      );
      expect(both.blocked?.kind, ReadySlotKind.gps);

      final SessionReadiness vehicleOnly = _resolve(obdId: 'obd-1');
      expect(vehicleOnly.blocked?.kind, ReadySlotKind.vehicle);
      expect(_resolve().blocked, isNull);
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
          bluetoothServiceProvider.overrideWithValue(FakeBluetoothService()),
          gpsPreviewProvider.overrideWith(
            (Ref ref) => const Stream<PositionFix>.empty(),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(sessionReadinessProvider).gps.usesPhone, isTrue);

      store.setString(pairedRaceBoxKey, 'rb-1');
      container.invalidate(pairedRaceBoxProvider);

      final ReadySlot gps = container.read(sessionReadinessProvider).gps;
      expect(gps.hardwareId, 'rb-1');
      expect(gps.usesPhone, isFalse);
    });

    test('a RaceBox link that drops and reconnects is asked for fixes again, '
        'rather than reporting the pre-drop fix as still current', () async {
      // The regression this exists for: [TelemetrySource.watch] documents
      // its stream as ending for good once a RaceBox's link drops — the
      // recorder relies on that to leave a gap rather than paper over a
      // lost link. But the readiness preview is read *before* anyone has
      // committed to a session, and nothing was re-asking the source for a
      // fresh stream on a reconnect: the tile kept whatever fix arrived
      // right before the drop and reported it, instantly, as the current
      // one — the card going straight to "ready" with an accuracy and
      // satellite count that were true a connection ago, not this one.
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..raceBoxFixes_ = <PositionFix>[
          PositionFix(
            position: const GeoPoint(latitude: 45, longitude: -122),
            timestamp: DateTime.utc(2026, 8, 6),
            accuracyM: 1,
            satellites: 16,
          ),
        ]
        ..setLink('rb-1', DeviceLinkState.connected);

      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore()
        ..setString(pairedRaceBoxKey, 'rb-1');

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          keyValueStoreProvider.overrideWithValue(prefs),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          bluetoothServiceProvider.overrideWithValue(bluetooth),
        ],
      );
      addTearDown(container.dispose);

      // Establishes the watch, the way a widget's first build would — the
      // link map itself resolves a tick later, which is one more legitimate
      // rebuild this settles out before the part under test starts.
      container.listen(sessionReadinessProvider, (_, _) {});
      await pumpEventQueue();
      await pumpEventQueue();
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.ready,
      );
      final int settledRequests = bluetooth.raceBoxRequests.length;

      // The radio genuinely drops — not a screen handover, which never
      // touches link state at all.
      bluetooth
        ..raceBoxFixes_ = <PositionFix>[]
        ..setLink('rb-1', DeviceLinkState.disconnected);
      await pumpEventQueue();
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.blocked,
      );

      // It reconnects, but has not produced a fresh fix yet.
      bluetooth.setLink('rb-1', DeviceLinkState.connected);
      await pumpEventQueue();

      expect(
        bluetooth.raceBoxRequests.length,
        greaterThan(settledRequests),
        reason: 'a real reconnect must ask the source for a fresh stream',
      );
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.acquiring,
      );
    });

    test('a logger the driver disconnected by hand is not reached for '
        'again', () async {
      // The other half of the rule above, and the complaint it came from: the
      // preview treats a dropped link as a reason to open a fresh one, which
      // is right for a RaceBox that went out of range and wrong for one the
      // driver just tapped Disconnect on. Tapped it and watched it reconnect
      // on its own, in fact — this is the assertion that it does not.
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..raceBoxFixes_ = <PositionFix>[
          PositionFix(
            position: const GeoPoint(latitude: 45, longitude: -122),
            timestamp: DateTime.utc(2026, 8, 6),
            accuracyM: 1,
            satellites: 16,
          ),
        ]
        ..setLink('rb-1', DeviceLinkState.connected);

      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore()
        ..setString(pairedRaceBoxKey, 'rb-1');

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          keyValueStoreProvider.overrideWithValue(prefs),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          bluetoothServiceProvider.overrideWithValue(bluetooth),
        ],
      );
      addTearDown(container.dispose);

      container.listen(sessionReadinessProvider, (_, _) {});
      await pumpEventQueue();
      await pumpEventQueue();
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.ready,
      );
      final int settledRequests = bluetooth.raceBoxRequests.length;

      // What the Disconnect button does, in the order it does it.
      container.read(manualDisconnectsProvider.notifier).hold('rb-1');
      bluetooth
        ..raceBoxFixes_ = <PositionFix>[]
        ..setLink('rb-1', DeviceLinkState.disconnected);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(
        bluetooth.raceBoxRequests.length,
        settledRequests,
        reason: 'the preview must not reopen the link the driver just closed',
      );
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.blocked,
      );

      // Letting go of the hold is not the same act as connecting, and no
      // longer stands in for one. `DeviceConnectionController.connect` does
      // both — it releases the hold *and* opens the link — because the
      // preview does not open links at all any more. That is what keeps a
      // failed attempt from becoming a retry loop.
      container.read(manualDisconnectsProvider.notifier).release('rb-1');
      await pumpEventQueue();
      expect(
        bluetooth.raceBoxRequests.length,
        settledRequests,
        reason: 'nothing has reconnected the device yet',
      );

      // The link coming back is what returns the preview to it.
      bluetooth
        ..raceBoxFixes_ = <PositionFix>[
          PositionFix(
            position: const GeoPoint(latitude: 45, longitude: -122),
            timestamp: DateTime.utc(2026, 8, 6),
            accuracyM: 1,
            satellites: 16,
          ),
        ]
        ..setLink('rb-1', DeviceLinkState.connected);
      await pumpEventQueue();

      expect(bluetooth.raceBoxRequests.length, greaterThan(settledRequests));
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.ready,
      );
    });

    test(
      'a RaceBox that will not answer is asked once, not on a loop',
      () async {
        // The complaint this exists for: with nothing bounding a connect, a
        // RaceBox sat on "Connecting" forever. Bounding it was only half the
        // fix — once an attempt could fail, the preview turned that into a
        // loop, because it rebuilds on every link-state change and used to
        // reach for the device again each time. A logger left at home would
        // hold the radio in a twelve-second scan for as long as the tab was
        // open.
        final FakeBluetoothService bluetooth = FakeBluetoothService()
          ..setLink('rb-1', DeviceLinkState.disconnected);

        final InMemoryKeyValueStore prefs = InMemoryKeyValueStore()
          ..setString(pairedRaceBoxKey, 'rb-1');

        final ProviderContainer container = ProviderContainer(
          overrides: <Override>[
            keyValueStoreProvider.overrideWithValue(prefs),
            locationServiceProvider.overrideWithValue(FakeLocationService()),
            bluetoothServiceProvider.overrideWithValue(bluetooth),
          ],
        );
        addTearDown(container.dispose);

        container.listen(sessionReadinessProvider, (_, _) {});
        await pumpEventQueue();
        await pumpEventQueue();

        // An attempt that gives up, and the link state churn that follows it.
        for (int attempt = 0; attempt < 3; attempt++) {
          bluetooth.setLink('rb-1', DeviceLinkState.connecting);
          await pumpEventQueue();
          bluetooth.setLink('rb-1', DeviceLinkState.disconnected);
          await pumpEventQueue();
        }

        expect(
          bluetooth.raceBoxRequests,
          isEmpty,
          reason: 'a preview that never opens links cannot loop on a failure',
        );
        expect(
          container.read(sessionReadinessProvider).gps.state,
          ReadySlotState.blocked,
        );
      },
    );

    testWidgets('phone GPS stops the moment the app is hidden, and an old fix '
        'does not count as a new one on return', (WidgetTester tester) async {
      final StreamController<PositionFix> fixes =
          StreamController<PositionFix>.broadcast();
      addTearDown(fixes.close);
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          locationServiceProvider.overrideWithValue(
            FakeLocationService(fixes: fixes.stream),
          ),
          bluetoothServiceProvider.overrideWithValue(FakeBluetoothService()),
        ],
      );
      addTearDown(container.dispose);
      container.listen(sessionReadinessProvider, (_, _) {});
      await tester.pump();
      fixes.add(
        PositionFix(
          position: const GeoPoint(latitude: 45, longitude: -122),
          timestamp: DateTime.utc(2026, 8, 6),
          accuracyM: 4,
        ),
      );
      await tester.pump();
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.ready,
      );

      // A permission prompt or Control Centre is not leaving the app.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(fixes.hasListener, isTrue);

      // No pump before the check: a hidden app draws no frames.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(fixes.hasListener, isFalse);
      // Something asking while hidden must not light it again.
      container.read(sessionReadinessProvider);
      expect(fixes.hasListener, isFalse);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(
        container.read(sessionReadinessProvider).gps.state,
        ReadySlotState.acquiring,
      );
      expect(fixes.hasListener, isTrue);
      // Lets Riverpod's own zero-length timer run out.
      await tester.pump(const Duration(milliseconds: 1));
    });
  });
}
