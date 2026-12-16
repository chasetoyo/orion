import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/devices/presentation/device_info_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_information.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';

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
  UnitSystem? units,
}) {
  final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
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
      home: DeviceInfoScreen(device: device),
    ),
  );
}

void main() {
  testWidgets('no reading appears here at all', (WidgetTester tester) async {
    // Charge, link and GPS live on the detail screen's strip. Repeating them
    // here would give a driver two places to read the same number, which is two
    // places for them to disagree while one of them is a frame behind.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setBattery(
        'RACEBOX-3241059358',
        const DeviceBattery(percent: 14, isCharging: false),
      )
      ..setGpsSignal(
        'RACEBOX-3241059358',
        const DeviceGpsSignal(satellites: 9, accuracyM: 3),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(find.text('Battery'), findsNothing);
    expect(find.text('14%'), findsNothing);
    expect(find.text('GPS signal'), findsNothing);
    expect(find.text('Status'), findsNothing);
    expect(find.text('Connected'), findsNothing);
  });

  testWidgets('a RaceBox reports what it published about itself', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setDeviceInformation(
        'RACEBOX-3241059358',
        const DeviceInformation(
          modelNumber: 'RaceBox Mini',
          serialNumber: '3241059358',
          firmwareRevision: '2.3',
          hardwareRevision: '4.1',
          manufacturer: 'RaceBox',
        ),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(find.text('Model'), findsOneWidget);
    // Once as the header's device type, once as this row's model.
    expect(find.text('RaceBox Mini'), findsNWidgets(2));
    expect(find.text('Serial number'), findsOneWidget);
    expect(find.text('3241059358'), findsOneWidget);
    expect(find.text('Firmware revision'), findsOneWidget);
    expect(find.text('2.3'), findsOneWidget);
    expect(find.text('Hardware revision'), findsOneWidget);
    expect(find.text('4.1'), findsOneWidget);
    expect(find.text('Manufacturer'), findsOneWidget);
    // The serial the device published, not this app's own identifier scheme,
    // which means nothing to a driver holding the hardware.
    expect(find.textContaining('RACEBOX-'), findsNothing);
  });

  testWidgets('a field the device does not publish reads as unknown', (
    WidgetTester tester,
  ) async {
    // Every characteristic in the service is optional, so the row is there and
    // the value is the placeholder — the table's shape must not depend on what
    // one unit happened to answer.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setDeviceInformation(
        'RACEBOX-3241059358',
        const DeviceInformation(firmwareRevision: '2.3'),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(find.text('2.3'), findsOneWidget);
    expect(find.text('Hardware revision'), findsOneWidget);
    expect(find.text('--'), findsWidgets);
  });

  testWidgets('the rows survive a link this screen never mentions', (
    WidgetTester tester,
  ) async {
    // A firmware revision does not stop being true because the device went out
    // of range, and nothing on this screen is allowed to change when it does.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setDeviceInformation(
        'RACEBOX-3241059358',
        const DeviceInformation(firmwareRevision: '2.3'),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await tester.pumpAndSettle();

    expect(find.text('2.3'), findsOneWidget);
    expect(find.text('Not connected'), findsNothing);
  });

  testWidgets('an adapter is not described by a service it does not carry', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(bluetooth: FakeBluetoothService(), device: _adapter),
    );
    await tester.pumpAndSettle();

    expect(find.text('Model'), findsNothing);
    expect(find.text('Manufacturer'), findsNothing);
    // What it is called applies to any device.
    expect(find.text('My Veepeak'), findsOneWidget);
  });
}
