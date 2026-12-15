import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/features/devices/presentation/device_kind_screen.dart';
import 'package:orion/features/devices/presentation/devices_screen.dart';
import 'package:orion/features/devices/presentation/pairing_screen.dart';
import 'package:orion/features/devices/presentation/widgets/device_battery_readout.dart';
import 'package:orion/features/devices/presentation/widgets/device_card.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_notice.dart';
import 'package:orion/widgets/rl_sheet.dart';
import 'package:orion/widgets/rl_swipe_action.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

Map<String, Object?> _deviceJson({
  String id = 'device-1',
  String name = 'My Veepeak',
  String mac = 'AA:BB:CC:DD:EE:FF',
  int type = 2,
}) {
  return <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'device_type': type,
    'device_name': name,
    'mac_address': mac,
  };
}

Widget _host({required List<Object?> script, FakeBluetoothService? bluetooth}) {
  return ProviderScope(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(ScriptedHttpService(script)),
      // Without this the screen constructs the real BLE backend and reaches a
      // platform channel on the first build.
      bluetoothServiceProvider.overrideWithValue(
        bluetooth ?? FakeBluetoothService(),
      ),
      // The controller mirrors a paired RaceBox into local storage on every
      // change to the list.
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const DevicesScreen(),
    ),
  );
}

/// The sheet's confirm button. Scoped to the sheet because the swipe panel
/// behind the card carries the same word.
final Finder _sheetConfirm = find.descendant(
  of: find.byType(RlSheet),
  matching: find.text('Remove'),
);

/// Text on the pushed kind screen. The device cards on the list route behind
/// it carry the same type labels, so an unscoped finder matches twice.
Finder _onKindScreen(String text) => find.descendant(
  of: find.byType(DeviceKindScreen),
  matching: find.text(text),
);

/// Drags a card far enough left to arm the remove action, then releases.
Future<void> _swipeToRemove(WidgetTester tester) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(find.byType(RlSwipeAction).first),
  );
  for (int i = 0; i < 8; i++) {
    await gesture.moveBy(const Offset(-12, 0));
    await tester.pump();
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists paired devices, named by what they are', (
    WidgetTester tester,
  ) async {
    // The card carries the device type, not the name on the account row. An
    // account holds one device per type, so the type is what tells two cards
    // apart — and "My Veepeak" says nothing "VEEPEAK" does not. The name is
    // still the first row of the detail screen, where there is room for it.
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[
            _deviceJson(),
            _deviceJson(
              id: 'device-2',
              name: 'Spare',
              mac: 'RACEBOX-3241059358',
              type: 1,
            ),
          ],
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DeviceCard), findsNWidgets(2));
    expect(find.text('VEEPEAK'), findsOneWidget);
    expect(find.text('RaceBox Mini'), findsOneWidget);
  });

  testWidgets('an empty list offers one way to add, not two', (
    WidgetTester tester,
  ) async {
    // The empty state's button is the call to action here, so the floating
    // `+` would be a second affordance for the same single thing.
    await tester.pumpWidget(_host(script: <Object?>[<Object?>[]]));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add_rounded), findsNothing);
    expect(find.text('Add device'), findsOneWidget);
  });

  testWidgets('a populated list gets the floating add button back', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
      ),
    );
    await tester.pumpAndSettle();

    // No empty state to carry the action, so the FAB is the only one.
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.text('Add device'), findsNothing);
  });

  testWidgets('shows the empty state when nothing is paired', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(script: <Object?>[<Object?>[]]));
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(find.byType(DeviceCard), findsNothing);
  });

  testWidgets('never puts the hardware identifier on a card', (
    WidgetTester tester,
  ) async {
    // A MAC address or a CoreBluetooth UUID is not something a driver can act
    // on, and it cannot even tell two cards apart — an account holds one
    // device per type. It used to be the third line on every card.
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[
            _deviceJson(),
            _deviceJson(
              id: 'device-2',
              name: 'iPhone-paired',
              mac: 'E1F5A2B3-4C6D-4F1E-9A2B-7C3D5E8F1A2B',
            ),
          ],
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('AA:BB:CC:DD:EE:FF'), findsNothing);
    expect(find.textContaining('E1F5A2B3-4C6D'), findsNothing);
  });

  testWidgets('a card reports charge once the device has sent some', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('AA:BB:CC:DD:EE:FF', DeviceLinkState.connected)
      ..setBattery(
        'AA:BB:CC:DD:EE:FF',
        const DeviceBattery(percent: 64, isCharging: false),
      );

    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('64%'), findsOneWidget);
  });

  testWidgets('a card with no reading shows no charge at all', (
    WidgetTester tester,
  ) async {
    // Absence means "this device has not said", never "empty". A placeholder
    // would be a guess about the one number a driver would act on.
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DeviceBatteryReadout), findsNothing);
  });

  testWidgets('charging outranks low, so a low number is not warned about', (
    WidgetTester tester,
  ) async {
    // Connected, because the card only reports charge off a live link — a
    // reading from a device that is no longer answering is stale.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('AA:BB:CC:DD:EE:FF', DeviceLinkState.connected)
      ..setBattery(
        'AA:BB:CC:DD:EE:FF',
        const DeviceBattery(percent: 12, isCharging: true),
      );

    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    // The bolt carries "charging", not a second word beside the figure.
    expect(find.text('12%'), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
  });

  testWidgets('shows the live link state on the card', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..setLink('AA:BB:CC:DD:EE:FF', DeviceLinkState.connected);

    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('a device with no live link reads as not connected', (
    WidgetTester tester,
  ) async {
    // Deliberately not "in range": the pill reports the link this app holds,
    // and a device it has never connected to in this session is honestly
    // disconnected however close it happens to be.
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('tapping a card opens that device', (WidgetTester tester) async {
    // Every device is tappable now, not only an adapter. A RaceBox that will
    // not connect used to offer the driver nothing at all to do about it.
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson(name: 'My RaceBox', type: 1)],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DeviceCard));
    await tester.pumpAndSettle();

    expect(find.byType(DeviceDetailScreen), findsOneWidget);
    // And connected, which is the whole chain working: loading the list
    // mirrors the pairing into local storage, and the reconnector reads that
    // mirror rather than the endpoint.
    expect(bluetooth.connectRequests, hasLength(1));
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('swiping a card opens the confirmation sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
      ),
    );
    await tester.pumpAndSettle();

    await _swipeToRemove(tester);

    expect(find.byType(RlSheet), findsOneWidget);
    expect(find.text('Remove this device?'), findsOneWidget);
    // The swipe alone never removes anything — the sheet is the decision.
    expect(find.byType(DeviceCard), findsOneWidget);
  });

  testWidgets('cancelling the sheet leaves the card', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    await _swipeToRemove(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(DeviceCard), findsOneWidget);
    expect(bluetooth.forgotten, isEmpty);
  });

  // The invariant, end to end through the UI.
  testWidgets('a failed removal leaves the card and shows a notice', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
          const ServerFailure(statusCode: 500),
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    await _swipeToRemove(tester);
    await tester.tap(_sheetConfirm);
    await tester.pumpAndSettle();

    expect(find.byType(DeviceCard), findsOneWidget);
    expect(find.byType(RlNotice), findsOneWidget);
    // Nothing local was touched either: the account still holds the device.
    expect(bluetooth.forgotten, isEmpty);
  });

  testWidgets('a successful removal drops the card', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService();
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
          null,
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    await _swipeToRemove(tester);
    await tester.tap(_sheetConfirm);
    await tester.pumpAndSettle();

    expect(find.byType(DeviceCard), findsNothing);
    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(bluetooth.forgotten, <String>['AA:BB:CC:DD:EE:FF']);
  });

  testWidgets('a failed load shows a notice without blanking the list', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(script: <Object?>[const NetworkFailure()]));
    await tester.pumpAndSettle();

    expect(find.byType(RlNotice), findsOneWidget);
    // Never loaded, so no empty state either — claiming "no devices paired"
    // when the request simply failed would be a different lie.
    expect(find.byType(RlEmptyState), findsNothing);
  });

  testWidgets('adding a device with the radio off asks for it, once', (
    WidgetTester tester,
  ) async {
    // The gate sits ahead of the kind screen: asking which device is being
    // paired and only then admitting Bluetooth is off wastes the answer.
    final FakeBluetoothService bluetooth = FakeBluetoothService()
      ..availabilityResult = BluetoothAvailability.adapterOff;
    await tester.pumpWidget(
      _host(
        script: <Object?>[
          <Object?>[_deviceJson()],
        ],
        bluetooth: bluetooth,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(find.byType(DeviceKindScreen), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Cancelling means cancelling. It must not fall through to the scan.
    expect(find.byType(RlSheet), findsNothing);
    expect(find.byType(DeviceKindScreen), findsNothing);
    expect(bluetooth.scanCount, 0);
  });

  testWidgets(
    'picking a type pushes pairing on top of the kind screen, not in its '
    'place',
    (WidgetTester tester) async {
      final FakeBluetoothService bluetooth = FakeBluetoothService(
        scanResults: <DiscoveredDevice>[
          const DiscoveredDevice(
            platformId: 'aa:bb:cc:dd:ee:ff',
            name: 'OBDII',
            rssi: -55,
            type: ApiDeviceType.veepeak,
          ),
        ],
      );
      await tester.pumpWidget(
        _host(script: <Object?>[<Object?>[]], bluetooth: bluetooth),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add device'));
      await tester.pumpAndSettle();

      expect(find.byType(DeviceKindScreen), findsOneWidget);

      await tester.tap(_onKindScreen('VEEPEAK'));
      await tester.pumpAndSettle();

      // Pushed on top of the picker, not in its place — a back gesture from
      // here has somewhere other than the device list to land on. The picker
      // is offstage (obscured by the opaque pairing route on top of it), so
      // the finder has to be told not to skip it.
      expect(find.byType(PairingScreen), findsOneWidget);
      expect(
        find.byType(DeviceKindScreen, skipOffstage: false),
        findsOneWidget,
      );
    },
  );

  group('one device per type', () {
    testWidgets('the kind screen greys out a type already paired', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          script: <Object?>[
            <Object?>[_deviceJson()],
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(DeviceKindScreen), findsOneWidget);
      // Disabled, not hidden: a driver who cannot find VEEPEAK in the list is
      // worse off than one who sees it greyed out and reads why.
      expect(_onKindScreen('VEEPEAK'), findsOneWidget);
      expect(_onKindScreen('Already paired'), findsOneWidget);
    });

    testWidgets('tapping a paired type does nothing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          script: <Object?>[
            <Object?>[_deviceJson()],
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(_onKindScreen('VEEPEAK'));
      await tester.pumpAndSettle();

      // Still on the kind screen — the card has no tap handler, so nothing was
      // chosen and no pairing screen was pushed.
      expect(find.byType(DeviceKindScreen), findsOneWidget);
    });

    testWidgets('the free type is still selectable', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          script: <Object?>[
            <Object?>[_deviceJson()],
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      expect(_onKindScreen('Already paired'), findsOneWidget);
      // One card disabled, one not — the rule is one of each, not one total.
      expect(_onKindScreen('RaceBox Mini'), findsOneWidget);
    });

    testWidgets('with every type paired the add action is disabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          script: <Object?>[
            <Object?>[
              _deviceJson(),
              _deviceJson(
                id: 'device-2',
                name: 'My RaceBox',
                mac: 'RB-1',
                type: 1,
              ),
            ],
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      // Nothing left to pair, so the kind screen never opens rather than
      // opening with every card greyed out.
      expect(find.byType(DeviceKindScreen), findsNothing);
    });
  });
}
