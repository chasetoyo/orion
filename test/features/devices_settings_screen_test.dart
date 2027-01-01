import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/obd/presentation/obd_screen.dart';
import 'package:orion/features/settings/presentation/devices_settings_screen.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/widgets/rl_nav_card.dart';
import 'package:orion/widgets/rl_switch.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_track_store.dart';

/// A fix the phone has already produced — without one the GPS card sits in
/// "acquiring" forever, which keeps `ReadyTile`'s pulse animating and
/// `pumpAndSettle` never returns.
final PositionFix _fix = PositionFix(
  position: const GeoPoint(latitude: 39.1, longitude: -77.9),
  timestamp: DateTime.utc(2026, 7, 20, 10),
  accuracyM: 4,
);

Widget _host(InMemoryKeyValueStore store) {
  return ProviderScope(
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(store),
      // `ReadyTile`'s GPS card pulls in the same dependency graph the lap
      // timer screen does. None of these tests are about a live fix, so the
      // preview is short-circuited the same way `lap_timer_screen_test.dart`
      // does — otherwise this hits real platform channels.
      bluetoothServiceProvider.overrideWithValue(FakeBluetoothService()),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
      gpsPreviewProvider.overrideWith(
        (Ref ref) => Stream<PositionFix>.value(_fix),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const DevicesSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('it is two doors and nothing else', (WidgetTester tester) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    expect(find.text('GPS'), findsOneWidget);
    expect(find.text('OBD-II'), findsOneWidget);
    expect(find.byType(RlNavCard), findsNWidgets(2));
    // The switch that used to sit under them is gone: a driver cannot turn the
    // pre-start warning off any more, so there is nothing here to toggle.
    expect(find.byType(RlSwitch), findsNothing);
  });

  testWidgets('the channel count waits for a paired adapter', (
    WidgetTester tester,
  ) async {
    final Finder count = find.textContaining(RegExp(r'^\d+/\d+$'));

    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();
    expect(find.text('No adapter paired'), findsOneWidget);
    expect(count, findsNothing);

    final InMemoryKeyValueStore paired = InMemoryKeyValueStore();
    await paired.setString(pairedObdAdapterKey, 'adapter-1');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_host(paired));
    await tester.pump();
    expect(count, findsOneWidget);
  });

  testWidgets('tapping the GPS row opens its settings screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GPS'));
    await tester.pumpAndSettle();

    expect(find.byType(GpsSourceSettingsScreen), findsOneWidget);
  });

  testWidgets('tapping the OBD-II row opens the adapter screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('OBD-II'));
    await tester.pumpAndSettle();

    expect(find.byType(ObdScreen), findsOneWidget);
  });
}
