import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
          hardwareId: 'rb-1',
          battery: DeviceBattery(percent: 87, isCharging: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GPS'), findsOneWidget);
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
          state: ReadySlotState.degraded,
          type: ApiDeviceType.raceBoxMini,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Phone GPS'), findsOneWidget);
    expect(find.text('Lower accuracy'), findsOneWidget);
  });

  testWidgets('an unpaired vehicle slot says so and invites a tap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.vehicle,
          state: ReadySlotState.missing,
          type: ApiDeviceType.veepeak,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vehicle'), findsOneWidget);
    expect(find.text('Not paired'), findsOneWidget);
    expect(find.text('Tap to pair'), findsOneWidget);
  });

  testWidgets('it reports taps', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.vehicle,
          state: ReadySlotState.missing,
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

  testWidgets('a connecting tile settles — the pulse must not hang tests', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.connecting,
          type: ApiDeviceType.raceBoxMini,
          hardwareId: 'rb-1',
        ),
      ),
    );
    // Not pumpAndSettle: a repeating pulse never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Connecting'), findsOneWidget);
  });

  testWidgets('a phone fix reports its accuracy but claims no satellites', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.degraded,
          type: ApiDeviceType.raceBoxMini,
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
          hardwareId: 'rb-1',
          quality: GpsQuality(accuracyM: 2, satellites: 14),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('14 sats'), findsOneWidget);
  });

  testWidgets('no fix yet says so, before anyone commits to a session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ReadySlot(
          kind: ReadySlotKind.gps,
          state: ReadySlotState.degraded,
          type: ApiDeviceType.raceBoxMini,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No fix yet'), findsOneWidget);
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

    expect(find.text('No fix yet'), findsNothing);
    expect(find.textContaining('sats'), findsNothing);
  });
}
