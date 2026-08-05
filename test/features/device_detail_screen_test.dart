import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_notice.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

const ApiDevice _raceBox = ApiDevice(
  id: 'device-1',
  deviceType: ApiDeviceType.raceBoxMini,
  deviceName: 'RaceBox Mini 3241059358',
  hardwareId: 'RACEBOX-3241059358',
);

const ApiDevice _adapter = ApiDevice(
  id: 'device-2',
  deviceType: ApiDeviceType.veepeak,
  deviceName: 'My Veepeak',
  hardwareId: 'AA:BB:CC:DD:EE:FF',
);

Widget _host({
  required FakeBluetoothService bluetooth,
  ApiDevice device = _raceBox,
  bool remembered = true,
  UnitSystem? units,
}) {
  final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
  if (remembered) {
    prefs.setString(
      device.deviceType == ApiDeviceType.raceBoxMini
          ? pairedRaceBoxKey
          : pairedObdAdapterKey,
      device.hardwareId,
    );
  }
  if (units != null) prefs.setString('settings.units', units.name);

  return ProviderScope(
    overrides: <Override>[
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      keyValueStoreProvider.overrideWithValue(prefs),
      httpServiceProvider.overrideWithValue(ScriptedHttpService(<Object?>[])),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: DeviceDetailScreen(device: device),
    ),
  );
}

Finder _button(String label) => find.widgetWithText(RlButton, label);

void main() {
  testWidgets('a connected device is not offered a Connect button', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('Connected'), findsOneWidget);
    expect(_button('Connect'), findsNothing);
  });

  testWidgets('a RaceBox reports its charge, and warns when it is low', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setBattery(
        'RACEBOX-3241059358',
        const DeviceBattery(percent: 14, isCharging: false),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('Battery'), findsOneWidget);
    expect(find.text('14%'), findsOneWidget);
    expect(find.text('Charge this before your next session.'), findsOneWidget);
  });

  testWidgets('a healthy charge is reported without the warning', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setBattery(
        'RACEBOX-3241059358',
        const DeviceBattery(percent: 88, isCharging: false),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('88%'), findsOneWidget);
    expect(find.text('Charge this before your next session.'), findsNothing);
  });

  testWidgets('GPS signal shows accuracy and satellite count', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setGpsSignal(
        'RACEBOX-3241059358',
        const DeviceGpsSignal(satellites: 9, accuracyM: 3),
      );

    await tester.pumpWidget(
      _host(bluetooth: bluetooth, remembered: false, units: UnitSystem.metric),
    );
    await tester.pumpAndSettle();

    expect(find.text('GPS signal'), findsOneWidget);
    expect(find.text('±3 m · 9 sats'), findsOneWidget);
  });

  testWidgets('a satellite count with no fix yet is shown alone', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setGpsSignal(
        'RACEBOX-3241059358',
        const DeviceGpsSignal(satellites: 4),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('4 sats'), findsOneWidget);
  });

  testWidgets(
    'a connected device offers a Disconnect button that disconnects',
    (WidgetTester tester) async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

      await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
      await tester.pumpAndSettle();

      await tester.tap(_button('Disconnect'));
      await tester.pumpAndSettle();

      expect(bluetooth.disconnected, <String>['RACEBOX-3241059358']);
    },
  );

  testWidgets('the serial number is shown without its RACEBOX- prefix', (
    WidgetTester tester,
  ) async {
    // The digits are the unit's own serial, printed on the device — worth
    // showing. The `RACEBOX-` wrapper is this app's own identifier scheme and
    // means nothing to a driver holding the hardware.
    await tester.pumpWidget(
      _host(bluetooth: FakeBluetoothService(), remembered: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('3241059358'), findsOneWidget);
    expect(find.textContaining('RACEBOX-'), findsNothing);
  });

  testWidgets('a disconnected device gets a Connect button that connects', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('Not connected'), findsOneWidget);
    await tester.tap(_button('Connect'));
    await tester.pumpAndSettle();

    expect(
      bluetooth.connectRequests,
      <({String hardwareId, ApiDeviceType type})>[
        (hardwareId: 'RACEBOX-3241059358', type: ApiDeviceType.raceBoxMini),
      ],
    );
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('an attempt in flight reads as connecting, not as a failure', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectGate = Completer<void>()
      ..connectFailures['RACEBOX-3241059358'] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();
    await tester.tap(_button('Connect'));
    await tester.pump();

    expect(find.text('Connecting'), findsOneWidget);
    // The failure is already scripted, but it has not happened yet. Showing it
    // now would have the driver reading about a different attempt.
    expect(find.byType(RlNotice), findsNothing);
    expect(_button('Pair again'), findsNothing);

    bluetooth.connectGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a device that could not be found offers a re-pair', (
    WidgetTester tester,
  ) async {
    // The scenario this whole path exists for: the driver forgot the device in
    // the phone's Bluetooth settings, so the identifier Orion recorded no
    // longer matches anything advertising.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectFailures['RACEBOX-3241059358'] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "Couldn't find that device nearby. Check it's powered on and in range.",
      ),
      findsOneWidget,
    );
    expect(find.text("Can't find this device"), findsOneWidget);
    expect(_button('Pair again'), findsOneWidget);
  });

  testWidgets('a device that refused the link is not told to re-pair', (
    WidgetTester tester,
  ) async {
    // It answered, so the pairing is fine. Suggesting a re-pair here would
    // teach drivers to unpair hardware that was only out of range.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..connectFailures['RACEBOX-3241059358'] = const BluetoothFailure(
        BluetoothFailureReason.connectionFailed,
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(find.byType(RlNotice), findsOneWidget);
    expect(_button('Pair again'), findsNothing);
  });

  testWidgets('only an adapter offers its channel list', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        bluetooth: FakeBluetoothService(),
        device: _adapter,
        remembered: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Engine channels'), findsOneWidget);

    await tester.pumpWidget(
      _host(bluetooth: FakeBluetoothService(), remembered: false),
    );
    await tester.pumpAndSettle();
    // A RaceBox streams what it streams; there is nothing to configure.
    expect(find.text('Engine channels'), findsNothing);
  });
}
