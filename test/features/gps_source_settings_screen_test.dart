import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

final PositionFix _fix = PositionFix(
  position: const GeoPoint(latitude: 39.1, longitude: -77.9),
  timestamp: DateTime.utc(2026, 7, 20, 10),
  accuracyM: 4,
);

Map<String, Object?> _raceBoxJson({String hardwareId = 'RB-123456'}) {
  return <String, Object?>{
    'id': 'device-1',
    'user_id': 'user-1',
    'device_type': 1,
    'device_name': 'My RaceBox',
    'mac_address': hardwareId,
  };
}

Widget _host({
  String? pairedRaceBox,
  DeviceLinkState raceBoxLink = DeviceLinkState.connected,
  LocationAvailability availability = LocationAvailability.grantedAlways,
  PositionFix? fix,
}) {
  final InMemoryKeyValueStore store = InMemoryKeyValueStore();
  if (pairedRaceBox != null) {
    store.setString(pairedRaceBoxKey, pairedRaceBox);
  }

  final FakeBluetoothService bluetooth = FakeBluetoothService();
  if (pairedRaceBox != null && raceBoxLink != DeviceLinkState.disconnected) {
    bluetooth.setLink(pairedRaceBox, raceBoxLink);
  }

  return ProviderScope(
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(store),
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(state: availability),
      ),
      gpsPreviewProvider.overrideWith(
        (Ref ref) => Stream<PositionFix>.value(fix ?? _fix),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          if (pairedRaceBox != null)
            <Object?>[_raceBoxJson(hardwareId: pairedRaceBox)],
        ]),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const GpsSourceSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('with nothing paired, the screen offers to pair one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    // The tile says what is true rather than a rate it cannot deliver, and the
    // row underneath is the way to make it true.
    expect(find.text('Not paired'), findsOneWidget);
    expect(find.text('Pair RaceBox Mini'), findsOneWidget);
  });

  testWidgets('selecting the phone persists the preference', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(GpsSourceSettingsScreen)),
    );
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.raceBox,
    );

    await tester.tap(find.text('Phone GPS'));
    await tester.pumpAndSettle();

    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.phone,
    );
  });

  testWidgets('selecting a paired RaceBox persists the preference', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(GpsSourceSettingsScreen)),
    );
    await container
        .read(gpsSourcePreferenceProvider.notifier)
        .set(GpsSourcePreference.phone);
    await tester.pumpAndSettle();

    // The tile, not the device row below it: choosing a receiver and going to
    // look at one are two different taps now.
    await tester.tap(find.text('RaceBox Mini').first);
    await tester.pumpAndSettle();

    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.raceBox,
    );
  });

  testWidgets('the device row reads the link and opens the device', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        pairedRaceBox: 'RB-123456',
        raceBoxLink: DeviceLinkState.disconnected,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Disconnected'), findsOneWidget);

    await tester.tap(find.text('RaceBox Mini').last);
    await tester.pumpAndSettle();

    // Everything a driver can do about the logger — reconnect it, read its
    // serials, unpair it — is one screen down, not scattered across this one.
    expect(find.byType(DeviceDetailScreen), findsOneWidget);
  });

  testWidgets('the device row reads Connected while the RaceBox answers', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    // Twice: the live card's status line, and the device row's own.
    expect(find.text('Connected'), findsNWidgets(2));
  });

  group('the live card', () {
    testWidgets('reads the fix the phone is producing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Connected'), findsOneWidget);
      // Imperial by default, converted at the edge like every other
      // measurement the app shows.
      expect(find.text('±13 ft'), findsOneWidget);
      // The handset reports no satellite count, and a receiver that is
      // solving cleanly without saying how is still a 3D fix.
      expect(find.text('—'), findsOneWidget);
      expect(find.text('3D'), findsOneWidget);
    });

    testWidgets('a RaceBox holding too few satellites reads as a weak fix', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RB-123456',
          fix: PositionFix(
            position: const GeoPoint(latitude: 39.1, longitude: -77.9),
            timestamp: DateTime.utc(2026, 7, 20, 10),
            accuracyM: 7,
            satellites: 5,
          ),
        ),
      );
      // Not `pumpAndSettle`: a weak fix breathes its status dot until the
      // state settles, which is the whole point of it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Weak fix'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('2D'), findsOneWidget);
    });

    testWidgets('a logger that is not answering shows no figures at all', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RB-123456',
          raceBoxLink: DeviceLinkState.disconnected,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Not connected'), findsOneWidget);
      // Accuracy, satellites and fix: a stale figure under a dead link would
      // describe a solution that is no longer arriving.
      expect(find.text('—'), findsNWidgets(3));
    });
  });
}
