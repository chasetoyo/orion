import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/devices/presentation/pairing_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

const DiscoveredDevice _adapter = DiscoveredDevice(
  platformId: 'aa:bb:cc:dd:ee:ff',
  name: 'OBDII',
  rssi: -55,
  type: ApiDeviceType.veepeak,
);

/// A screen that pushes the pairing screen, so a pop has somewhere to land —
/// which is the behaviour under test.
Widget _host({required FakeBluetoothService bluetooth}) {
  return ProviderScope(
    overrides: <Override>[
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      httpServiceProvider.overrideWithValue(ScriptedHttpService(<Object?>[])),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(PairingScreen.route(ApiDeviceType.veepeak)),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a ready radio scans and lists what it finds', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      scanResults: <DiscoveredDevice>[_adapter],
    );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await _open(tester);

    expect(find.byType(PairingScreen), findsOneWidget);
    expect(find.text('OBDII'), findsOneWidget);
  });

  testWidgets('the radio being off explains itself and leaves', (
    WidgetTester tester,
  ) async {
    // There is nothing for this screen to show without a radio: no scan, no
    // list, no rescan worth offering. It used to park on a full-screen notice
    // with a Retry, which is a screen whose only content is an apology.
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      availabilityResult: BluetoothAvailability.adapterOff,
    );

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await _open(tester);

    // The sheet, over a screen that is not pretending to scan behind it.
    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(find.text('Scanning…'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(PairingScreen), findsNothing);
    expect(bluetooth.scanCount, 0);
  });

  testWidgets('a permission never asked for is prompted, then scanned', (
    WidgetTester tester,
  ) async {
    final FakeBluetoothService bluetooth = FakeBluetoothService(
      availabilityResult: BluetoothAvailability.denied,
      scanResults: <DiscoveredDevice>[_adapter],
    )..requestResult = BluetoothAvailability.ready;

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await _open(tester);

    expect(bluetooth.requestCount, 1);
    expect(find.byType(PairingScreen), findsOneWidget);
    expect(find.text('OBDII'), findsOneWidget);
  });

  testWidgets('scanning again re-checks the radio it needs', (
    WidgetTester tester,
  ) async {
    // Bluetooth can be switched off while this screen is open. Without the
    // check, "Scan again" would run a scan that cannot work and then report
    // itself as simply having found nothing.
    final FakeBluetoothService bluetooth = FakeBluetoothService();

    await tester.pumpWidget(_host(bluetooth: bluetooth));
    await _open(tester);

    expect(find.text('No devices found'), findsOneWidget);
    bluetooth.availabilityResult = BluetoothAvailability.adapterOff;

    await tester.tap(find.text('Scan again'));
    await tester.pumpAndSettle();

    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(bluetooth.scanCount, 1, reason: 'the first scan, and no second');
    // Still here: a scan that could not start is not a reason to throw away
    // the screen the driver deliberately opened.
    expect(find.byType(PairingScreen), findsOneWidget);
  });
}
