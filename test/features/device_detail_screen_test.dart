import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/features/devices/presentation/device_info_screen.dart';
import 'package:orion/features/devices/presentation/widgets/device_action_row.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';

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
  if (units != null) prefs.setString('settings.units', units.name);
  if (remembered) {
    prefs.setString(
      device.deviceType == ApiDeviceType.raceBoxMini
          ? pairedRaceBoxKey
          : pairedObdAdapterKey,
      device.hardwareId,
    );
  }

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

/// A row in the screen's action list. Device info and Remove device both
/// live there — the screen has no buttons of its own.
Finder _action(String label) => find.widgetWithText(DeviceActionRow, label);

void main() {
  testWidgets('a connected device is not offered a Connect button', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('Connected'), findsOneWidget);
    expect(_action('Connect'), findsNothing);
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

  testWidgets('a charge from a link that has dropped is not shown at all', (
    WidgetTester tester,
  ) async {
    // The hero reports readings, not history. A percentage left on screen after
    // the device stopped answering is a number a driver would act on that is no
    // longer true.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setBattery(
        'RACEBOX-3241059358',
        const DeviceBattery(percent: 82, isCharging: false),
      );

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('82%'), findsNothing);
  });

  testWidgets('the strip reads across: charge, link and GPS together', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
      ..setBattery(
        'RACEBOX-3241059358',
        const DeviceBattery(percent: 88, isCharging: false),
      )
      ..setGpsSignal(
        'RACEBOX-3241059358',
        const DeviceGpsSignal(satellites: 9, accuracyM: 3),
      );

    await tester.pumpWidget(
      _host(bluetooth: bluetooth, remembered: false, units: UnitSystem.metric),
    );
    await tester.pumpAndSettle();

    expect(find.text('Battery'), findsOneWidget);
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('GPS signal'), findsOneWidget);
    // Accuracy is the headline once there is a fix; the satellite count rides
    // underneath rather than being crammed into the same figure.
    expect(find.text('±3 m'), findsOneWidget);
    expect(find.text('9 sats'), findsOneWidget);
  });

  testWidgets('with no fix yet, the satellite count is the GPS figure', (
    WidgetTester tester,
  ) async {
    // It is the only thing moving before a lock, and watching it climb is how
    // someone knows to keep waiting rather than to go and power-cycle the unit.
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

  testWidgets('an adapter gets only the cell it can answer', (
    WidgetTester tester,
  ) async {
    // A VEEPEAK carries neither a battery service nor a GNSS receiver. Two
    // columns of dashes would read as hardware that is failing to report.
    await tester.pumpWidget(
      _host(
        bluetooth: FakeBluetoothService(),
        device: _adapter,
        remembered: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Battery'), findsNothing);
    expect(find.text('GPS signal'), findsNothing);
  });

  testWidgets(
    'it is about the box, and offers no way back up to its settings',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          bluetooth: FakeBluetoothService(),
          device: _adapter,
          remembered: false,
        ),
      );
      await tester.pumpAndSettle();

      // The channel list is what this adapter is *for*, and it is the screen
      // that led here — a row back to it would be a loop.
      expect(find.text('OBD-II'), findsNothing);
      expect(find.text('Engine channels'), findsNothing);
    },
  );

  testWidgets('the actions are info, then remove', (WidgetTester tester) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<DeviceActionRow>(find.byType(DeviceActionRow))
          .map((DeviceActionRow row) => row.label),
      <String>['Device info', 'Remove device'],
    );
  });

  testWidgets('unpairing is the only row marked destructive', (
    WidgetTester tester,
  ) async {
    // It is the one action here that takes something away, and it sits at the
    // end of a list of ordinary ones — a driver reaching for it should not
    // have to read the others to be sure which is which.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(
      <String, bool>{
        for (final DeviceActionRow row in tester.widgetList<DeviceActionRow>(
          find.byType(DeviceActionRow),
        ))
          row.label: row.isDestructive,
      },
      <String, bool>{'Device info': false, 'Remove device': true},
    );
  });

  testWidgets('only the rows that go somewhere carry a chevron', (
    WidgetTester tester,
  ) async {
    // The chevron is a promise about where the tap goes. Unpairing opens a
    // sheet in place and disconnecting does not move at all, so neither gets
    // one — and a driver who sees a chevron can trust it.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    Finder chevronIn(String label) => find.descendant(
      of: _action(label),
      matching: find.byIcon(Icons.chevron_right_rounded),
    );

    expect(chevronIn('Device info'), findsOneWidget);
    expect(chevronIn('Remove device'), findsNothing);
  });

  testWidgets('the facts are one tap away, not stacked under the hero', (
    WidgetTester tester,
  ) async {
    // The split is the point of the screen: what a driver arrives asking is
    // whether the thing is reachable, and a dozen rows of revisions under the
    // answer buried it.
    await tester.pumpWidget(
      _host(bluetooth: FakeBluetoothService(), remembered: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Serial number'), findsNothing);

    await tester.tap(find.text('Device info'));
    await tester.pumpAndSettle();

    expect(find.byType(DeviceInfoScreen), findsOneWidget);
    expect(find.text('Serial number'), findsOneWidget);
  });
}
