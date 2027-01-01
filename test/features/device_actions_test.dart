import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/devices/presentation/device_info_screen.dart';
import 'package:orion/features/devices/presentation/widgets/device_action_row.dart';
import 'package:orion/features/devices/presentation/widgets/device_actions.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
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

Widget _host({
  required FakeBluetoothService bluetooth,
  bool remembered = true,
}) {
  final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
  if (remembered) prefs.setString(pairedRaceBoxKey, _raceBox.hardwareId);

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
      home: Scaffold(
        body: ListView(
          children: const <Widget>[DeviceActions(device: _raceBox)],
        ),
      ),
    ),
  );
}

/// A row in the screen's action list. Connect, Disconnect, Device info and
/// Remove device all live there now — the screen has no buttons of its own.
Finder _action(String label) => find.widgetWithText(DeviceActionRow, label);

/// A button inside a sheet the screen put up, which is the only place one is
/// left.
Finder _button(String label) => find.widgetWithText(RlButton, label);

void main() {
  testWidgets('a connected device is not offered a Connect button', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(_action('Disconnect'), findsOneWidget);
    expect(_action('Connect'), findsNothing);
  });

  testWidgets(
    'a connected device offers a Disconnect button that disconnects',
    (WidgetTester tester) async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

      await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
      await tester.pumpAndSettle();

      await tester.tap(_action('Disconnect'));
      await tester.pumpAndSettle();

      expect(bluetooth.disconnected, <String>['RACEBOX-3241059358']);
    },
  );

  testWidgets('a disconnected device gets a Connect button that connects', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    await tester.tap(_action('Connect'));
    await tester.pumpAndSettle();

    expect(
      bluetooth.connectRequests,
      <({String hardwareId, ApiDeviceType type})>[
        (hardwareId: 'RACEBOX-3241059358', type: ApiDeviceType.raceBoxMini),
      ],
    );
    expect(_action('Disconnect'), findsOneWidget);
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
    await tester.tap(_action('Connect'));
    await tester.pump();
    await tester.pump();

    expect(tester.widget<DeviceActionRow>(_action('Connect')).isBusy, isTrue);
    // The failure is already scripted, but it has not happened yet. Showing it
    // now would have the driver reading about a different attempt.
    expect(find.byType(RlNotice), findsNothing);

    bluetooth.connectGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('only a problem on the phone is explained', (
    WidgetTester tester,
  ) async {
    for (final BluetoothFailureReason reason in BluetoothFailureReason.values) {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..connectFailures['RACEBOX-3241059358'] = BluetoothFailure(reason);

      await tester.pumpWidget(
        KeyedSubtree(
          key: ValueKey<Object>(reason),
          child: _host(bluetooth: bluetooth),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_action('Connect'));
      await tester.pumpAndSettle();

      expect(find.byType(RlNotice), switch (reason) {
        BluetoothFailureReason.permissionDenied ||
        BluetoothFailureReason.adapterOff ||
        BluetoothFailureReason.unsupported => findsOneWidget,
        _ => findsNothing,
      }, reason: reason.name);
      expect(_action('Connect'), findsOneWidget);
    }
  });

  group('Bluetooth off', () {
    testWidgets('Connect still shows, and asks for the radio when pressed', (
      WidgetTester tester,
    ) async {
      // The button is never taken away: a driver who has switched Bluetooth on
      // since opening the screen has something to press, and one who has not
      // is told why in a sheet rather than by a screen that rearranged itself.
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..availabilityResult = BluetoothAvailability.adapterOff;

      await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
      await tester.pumpAndSettle();

      await tester.tap(_action('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('Bluetooth is off'), findsOneWidget);
      expect(bluetooth.connectRequests, isEmpty);

      // Orion's page in Settings has no Bluetooth switch on it.
      expect(_button('Open settings'), findsNothing);
      await tester.tap(_button('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Bluetooth is off'), findsNothing);
    });

    testWidgets('the sheet never mentions forgetting the device', (
      WidgetTester tester,
    ) async {
      // None of the supported devices bonds, so none has a row in the
      // phone's Bluetooth list to forget.
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..availabilityResult = BluetoothAvailability.deniedForever;

      await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
      await tester.pumpAndSettle();

      await tester.tap(_action('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('Bluetooth access is off'), findsOneWidget);
      expect(find.textContaining('forget'), findsNothing);
    });

    testWidgets('a permission never asked for is asked for, not deflected', (
      WidgetTester tester,
    ) async {
      // First run. Sending a driver to Settings for a permission the system
      // has never offered them is a dead end.
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..availabilityResult = BluetoothAvailability.denied
        ..requestResult = BluetoothAvailability.ready;

      await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
      await tester.pumpAndSettle();

      await tester.tap(_action('Connect'));
      await tester.pumpAndSettle();

      expect(bluetooth.requestCount, 1);
      expect(find.text('Bluetooth is off'), findsNothing);
      expect(
        bluetooth.connectRequests,
        <({String hardwareId, ApiDeviceType type})>[
          (hardwareId: 'RACEBOX-3241059358', type: ApiDeviceType.raceBoxMini),
        ],
      );
    });
  });

  testWidgets('the actions run info, link, remove — in that order', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('RACEBOX-3241059358', DeviceLinkState.connected);

    await tester.pumpWidget(_host(bluetooth: bluetooth, remembered: false));
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<DeviceActionRow>(find.byType(DeviceActionRow))
          .map((DeviceActionRow row) => row.label),
      <String>['Device info', 'Disconnect', 'Remove device'],
    );
  });

  testWidgets('the remove sheet names the device by its label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(bluetooth: FakeBluetoothService(), remembered: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(_action('Remove device'));
    await tester.pumpAndSettle();

    expect(find.textContaining('RaceBox Mini'), findsOneWidget);
    expect(find.textContaining('3241059358'), findsNothing);
  });

  testWidgets('unpairing is the only row marked destructive', (
    WidgetTester tester,
  ) async {
    // It is the one action here that takes something away, and it sits at the
    // end of a list of ordinary ones — a driver reaching for it should not
    // have to read three labels to be sure which is which.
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
      <String, bool>{
        'Device info': false,
        'Disconnect': false,
        'Remove device': true,
      },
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
    expect(chevronIn('Disconnect'), findsNothing);
  });

  testWidgets('the facts are one tap away, not in the list', (
    WidgetTester tester,
  ) async {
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
