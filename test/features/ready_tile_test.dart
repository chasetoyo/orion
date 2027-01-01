import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/features/lap_timer/presentation/widgets/ready_tile.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/device_battery.dart';

Widget _host(ReadySlot slot, {VoidCallback? onTap}) {
  return ProviderScope(
    // `unitsProvider` reads the driver's metric/imperial preference, so the
    // tile pulls the key-value store in behind it.
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: _app(slot, onTap: onTap),
  );
}

Widget _app(ReadySlot slot, {VoidCallback? onTap}) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    home: Scaffold(
      body: ReadyTile(slot: slot, onTap: onTap ?? () {}),
    ),
  );
}

void main() {
  testWidgets('a connected RaceBox names itself and shows its charge', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.ready,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
          battery: DeviceBattery(percent: 87, isCharging: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.satellite_alt_rounded), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^GPS, RaceBox')), findsOneWidget);
    expect(find.textContaining('RaceBox Mini'), findsOneWidget);
    expect(find.textContaining('87'), findsOneWidget);
  });

  testWidgets('an unpaired GPS slot offers the phone, not a failure', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.ready,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          usesPhone: true,
          quality: GpsQuality(accuracyM: 6),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Phone GPS'), findsOneWidget);
    // Working, and still room for something better.
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
  });

  testWidgets('an unpaired vehicle slot says so, and offers to pair', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.vehicle,
          state: ReadySlotState.absent,
          type: ApiDeviceType.veepeak,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OBD-II'), findsOneWidget);
    expect(find.byIcon(Icons.directions_car_rounded), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.text('Tap to pair'), findsOneWidget);
  });

  testWidgets('it reports taps', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.vehicle,
          state: ReadySlotState.absent,
          type: ApiDeviceType.veepeak,
        ),
        onTap: () => taps++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ReadyTile));
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('a connecting tile settles — the ring must not hang tests', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.connecting,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
        ),
      ),
    );
    // Not pumpAndSettle: the ring keeps turning.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('RaceBox Mini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone fix reports its accuracy but claims no satellites', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.ready,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          usesPhone: true,
          // Geolocator hands an app no space-vehicle count on either platform,
          // so the absence here is the honest reading, not a gap in the fake.
          quality: GpsQuality(accuracyM: 8),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('26 ft'), findsOneWidget);
    expect(find.textContaining('sats'), findsNothing);
  });

  testWidgets('a RaceBox fix reports accuracy and satellites', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.ready,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
          quality: GpsQuality(accuracyM: 2, satellites: 14),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('14 sats'), findsOneWidget);
  });

  testWidgets('a receiver with no fix turns without hanging the test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.acquiring,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
        ),
      ),
    );
    // Not pumpAndSettle: the ring keeps turning, and never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No GPS fix yet'), findsOneWidget);

    expect(find.textContaining('RaceBox Mini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a RaceBox with no fix yet already shows its charge', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.acquiring,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
          battery: DeviceBattery(percent: 87, isCharging: false),
        ),
      ),
    );
    // Not pumpAndSettle: the ring keeps turning.
    await tester.pump();

    expect(find.textContaining('87'), findsOneWidget);
    expect(find.textContaining('No GPS fix yet'), findsOneWidget);
  });

  testWidgets('a blocked slot names the hardware and says why', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.blocked,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
          blocker: ReadyBlocker.bluetoothOff,
          battery: DeviceBattery(percent: 87, isCharging: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('RaceBox Mini'), findsOneWidget);
    expect(find.text('Turn on Bluetooth'), findsOneWidget);
  });

  testWidgets('a resting GPS device says Start connects it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.resting,
          type: ApiDeviceType.raceBoxMini,
          deviceName: 'RaceBox Mini 3241059358',
          hardwareId: 'rb-1',
          battery: DeviceBattery(percent: 87, isCharging: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connects when you start'), findsOneWidget);
    expect(find.textContaining('87'), findsNothing);
  });

  testWidgets('the vehicle tile has no GPS quality line at all', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.vehicle,
          state: ReadySlotState.ready,
          type: ApiDeviceType.veepeak,
          hardwareId: 'obd-1',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('sats'), findsNothing);
    expect(find.text('Connected'), findsOneWidget);
  });
}
