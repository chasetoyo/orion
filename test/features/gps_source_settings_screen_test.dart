import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/devices/presentation/add_gps_device_screen.dart';
import 'package:orion/features/devices/presentation/device_info_screen.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_signal_bars.dart';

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
    'device_name': 'RaceBox Mini 3241059358',
    'mac_address': hardwareId,
  };
}

Widget _host({
  String? pairedRaceBox,
  int deviceType = 1,
  String deviceName = 'RaceBox Mini 3241059358',
  DeviceLinkState raceBoxLink = DeviceLinkState.connected,
  bool raceBoxUnreachable = false,
  LocationAvailability availability = LocationAvailability.grantedAlways,
  PositionFix? fix,
  bool hasFix = true,
  DeviceBattery? battery,
  DeviceGpsSignal? signal,
  List<PositionFix> raceBoxFixes = const <PositionFix>[],
}) {
  final InMemoryKeyValueStore store = InMemoryKeyValueStore();
  if (pairedRaceBox != null) {
    store.setString(pairedRaceBoxKey, pairedRaceBox);
  }

  final FakeBluetoothService bluetooth = FakeBluetoothService()
    ..gpsFixes_ = raceBoxFixes;
  if (pairedRaceBox != null && raceBoxLink != DeviceLinkState.disconnected) {
    bluetooth.setLink(pairedRaceBox, raceBoxLink);
  }
  if (pairedRaceBox != null) {
    if (battery != null) bluetooth.setBattery(pairedRaceBox, battery);
    if (signal != null) bluetooth.setGpsSignal(pairedRaceBox, signal);
  }
  // The device actions keep the reconnect sweep alive for as long as they are
  // on screen, and the fake connects on demand — so a logger that is meant to
  // stay down has to refuse, not merely start disconnected.
  if (pairedRaceBox != null && raceBoxUnreachable) {
    bluetooth.connectFailures[pairedRaceBox] = const BluetoothFailure(
      BluetoothFailureReason.deviceNotFound,
    );
  }

  return ProviderScope(
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(store),
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(
          state: availability,
          // Every listener gets its own, since a tab can be opened twice.
          fixes: Stream<PositionFix>.multi(
            (MultiStreamController<PositionFix> c) => c.add(_fix),
          ),
        ),
      ),
      gpsPreviewProvider.overrideWith(
        (Ref ref) => hasFix
            ? Stream<PositionFix>.value(fix ?? _fix)
            : const Stream<PositionFix>.empty(),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <Object?>[
            if (pairedRaceBox != null)
              <String, Object?>{
                ..._raceBoxJson(hardwareId: pairedRaceBox),
                'device_type': deviceType,
                'device_name': deviceName,
              },
          ],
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
  testWidgets('with nothing paired the phone is the standing choice', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(GpsSourceSettingsScreen)),
    );
    // A driver who has never owned a logger opens this screen on their own
    // handset's fix, not on an empty state about hardware they do not have.
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.phone,
    );
    expect(find.text('Not paired'), findsOneWidget);
    expect(find.text('Pair a GPS device'), findsNothing);
  });

  testWidgets('opening the device tab with none paired offers to pair one', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('GPS device'));
    await tester.pumpAndSettle();

    // The tile takes the choice; the body then admits there is nothing behind
    // it yet, rather than a panel of dashes for a receiver that does not exist.
    expect(find.text('No GPS device paired'), findsOneWidget);
    expect(find.text('Pair a GPS device'), findsOneWidget);
    expect(find.text('Accuracy'), findsNothing);

    // On the middle of the screen, not of the space under the header.
    final Rect mark = tester.getRect(
      find.byIcon(Icons.satellite_alt_rounded).last,
    );
    final Rect button = tester.getRect(find.byType(RlButton));
    // The mark sits in a 64pt disc.
    expect(
      (mark.center.dy - 32 + button.bottom) / 2,
      moreOrLessEquals(tester.view.physicalSize.height / 2, epsilon: 1),
    );
  });

  testWidgets('opening a tab only looks, and its button makes the switch', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(GpsSourceSettingsScreen)),
    );
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.device,
    );

    expect(find.text('25 Hz · In use'), findsOneWidget);

    await tester.tap(find.text('Phone GPS'));
    await tester.pumpAndSettle();
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.device,
    );
    // The phone's own reading, before anyone has switched to it.
    expect(find.text('Connected'), findsOneWidget);

    await tester.tap(find.text('Use phone GPS'));
    await tester.pumpAndSettle();
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.phone,
    );
    expect(
      container.read(keyValueStoreProvider).getString(gpsSourcePreferenceKey),
      'phone',
    );
    expect(find.text('1 Hz · In use'), findsOneWidget);
    expect(find.text('Use phone GPS'), findsNothing);
  });

  testWidgets('a RaceBox not in use shows its own fix', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        pairedRaceBox: 'RB-123456',
        raceBoxFixes: <PositionFix>[
          PositionFix(
            position: const GeoPoint(latitude: 39.1, longitude: -77.9),
            timestamp: DateTime.utc(2026, 7, 20, 10),
            accuracyM: 1,
            satellites: 21,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(GpsSourceSettingsScreen)),
    );
    await container
        .read(gpsSourcePreferenceProvider.notifier)
        .set(GpsSourcePreference.phone);
    await tester.pumpAndSettle();

    expect(find.text('±13 ft'), findsOneWidget);

    await tester.tap(find.text('RaceBox Mini'));
    await tester.pumpAndSettle();
    expect(find.text('21'), findsOneWidget);
    expect(find.text('±13 ft'), findsNothing);

    await tester.tap(find.text('Use RaceBox Mini'));
    await tester.pumpAndSettle();
    expect(
      container.read(gpsSourcePreferenceProvider),
      GpsSourcePreference.device,
    );
  });

  testWidgets('the RaceBox brings its own actions, and the phone does not', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    // Everything the devices tab used to own for this logger, on the tab that
    // is about it.
    expect(find.text('Device info'), findsOneWidget);
    expect(find.text('Remove device'), findsOneWidget);

    await tester.tap(find.text('Phone GPS'));
    await tester.pumpAndSettle();

    // A logger's Remove button has no business on screen while the handset is
    // the thing recording.
    expect(find.text('Device info'), findsNothing);
    expect(find.text('Remove device'), findsNothing);
  });

  testWidgets('a connected RaceBox offers to disconnect instead', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);
  });

  testWidgets('the info row leads to the device facts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RB-123456'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Device info'));
    await tester.pumpAndSettle();

    expect(find.byType(DeviceInfoScreen), findsOneWidget);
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
      // A handset reports neither satellites nor what kind of fix it has.
      expect(find.text('3D'), findsNothing);
      expect(find.text('SATELLITES'), findsNothing);
    });

    testWidgets('a phone that is far out reads as a weak fix', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          fix: PositionFix(
            position: const GeoPoint(latitude: 39.1, longitude: -77.9),
            timestamp: DateTime.utc(2026, 7, 20, 10),
            accuracyM: 20,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Weak fix'), findsOneWidget);
      expect(tester.widget<RlSignalBars>(find.byType(RlSignalBars)).lit, 1);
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

    testWidgets('a RaceBox with no fix yet shows its charge and satellites', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RB-123456',
          hasFix: false,
          battery: const DeviceBattery(percent: 82, isCharging: false),
          signal: const DeviceGpsSignal(satellites: 3),
        ),
      );
      // Not `pumpAndSettle`: the dot pulses while it looks for a fix.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Acquiring'), findsOneWidget);
      expect(find.text('82%'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      // Accuracy and fix still wait for a position.
      expect(find.text('—'), findsNWidgets(2));
    });

    testWidgets('a logger that is not answering shows no figures at all', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RB-123456',
          raceBoxLink: DeviceLinkState.disconnected,
          raceBoxUnreachable: true,
          battery: const DeviceBattery(percent: 82, isCharging: false),
          signal: const DeviceGpsSignal(satellites: 3),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Not connected'), findsOneWidget);
      // Accuracy, satellites and fix: a stale figure under a dead link would
      // describe a solution that is no longer arriving. Charge is not among
      // them — the corner gauge greys out and prints nothing rather than
      // spending a dash on it.
      expect(find.text('—'), findsNWidgets(3));
      expect(find.text('82%'), findsNothing);
    });
  });

  testWidgets('a paired Dragy goes by its name and its own rate', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        pairedRaceBox: 'DRAGY-123456',
        deviceType: 3,
        deviceName: 'DRG70-123456',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dragy'), findsWidgets);
    expect(find.text('10 Hz · In use'), findsOneWidget);
    expect(find.textContaining('RaceBox'), findsNothing);
    expect(find.text('Remove device'), findsOneWidget);
  });

  testWidgets('with nothing paired the button asks whose device it is', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    await tester.tap(find.text('GPS device'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pair a GPS device'));
    await tester.pumpAndSettle();

    expect(find.byType(AddGpsDeviceScreen), findsOneWidget);
    expect(find.text('Mini, Mini S, Micro'), findsOneWidget);
    expect(find.text('Pro, DRG70'), findsOneWidget);
  });
}
