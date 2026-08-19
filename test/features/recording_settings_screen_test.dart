import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/lap_timer/application/start_warning_preference.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/features/settings/presentation/recording_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/location/location_providers.dart';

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
      home: const RecordingSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('an unset preference reads as on', (WidgetTester tester) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isTrue);
  });

  testWidgets('turning it off persists and survives a rebuild', (
    WidgetTester tester,
  ) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Warn before starting'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isFalse);
    expect(store.getBool('lapTimer.warnBeforeStart'), isFalse);
  });

  testWidgets('a stored false is read back on build', (
    WidgetTester tester,
  ) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await store.setBool('lapTimer.warnBeforeStart', value: false);

    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isFalse);
  });

  testWidgets('it leads on to the OBD channels', (WidgetTester tester) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    expect(find.text('Engine channels'), findsOneWidget);
  });

  testWidgets('tapping the GPS source card opens its settings screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    expect(find.text('Phone GPS'), findsOneWidget);

    await tester.tap(find.text('Phone GPS'));
    await tester.pumpAndSettle();

    expect(find.byType(GpsSourceSettingsScreen), findsOneWidget);
  });
}
