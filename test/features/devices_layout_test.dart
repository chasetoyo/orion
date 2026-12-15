import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/features/devices/presentation/device_info_screen.dart';
import 'package:orion/features/devices/presentation/device_kind_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

const ApiDevice _raceBox = ApiDevice(
  id: 'device-1',
  deviceType: ApiDeviceType.raceBoxMini,
  deviceName: 'RaceBox Mini 3241059358',
  hardwareId: 'RACEBOX-3241059358',
);

Widget _host(Widget home, ThemeData theme, FakeBluetoothService bluetooth) {
  return ProviderScope(
    overrides: <Override>[
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      httpServiceProvider.overrideWithValue(ScriptedHttpService(<Object?>[])),
    ],
    child: MaterialApp(
      theme: theme,
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: home,
    ),
  );
}

/// The three device screens laid out on the narrowest phone we support, in both
/// themes.
///
/// Every screen here is mostly a row with something fixed on the right, which
/// is the arrangement that runs out of width first. The kind screen shipped
/// broken by 1.6pt on a 320pt display and no assertion about its content would
/// have caught it — an overflow is a rendering exception, not a wrong string.
void main() {
  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    // The strip is three cells across a 320pt page, so each gets under 90pt.
    // Both link states are pumped because they carry the widest text in
    // different columns and cannot occur together: a live link fills the
    // battery and GPS cells, while a dropped one puts the longest status word
    // in the middle.
    testWidgets('a reporting detail renders in $name at 320pt', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..setLink('RACEBOX-3241059358', DeviceLinkState.connected)
        ..setBattery(
          'RACEBOX-3241059358',
          const DeviceBattery(percent: 100, isCharging: true),
        )
        ..setGpsSignal(
          'RACEBOX-3241059358',
          const DeviceGpsSignal(satellites: 12, accuracyM: 3),
        );

      await tester.pumpWidget(
        _host(const DeviceDetailScreen(device: _raceBox), theme, bluetooth),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a silent detail renders in $name at 320pt', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const DeviceDetailScreen(device: _raceBox),
          theme,
          FakeBluetoothService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('info renders in $name at 320pt', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const DeviceInfoScreen(device: _raceBox),
          theme,
          FakeBluetoothService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('kind renders in $name at 320pt', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const DeviceKindScreen(
            paired: <ApiDeviceType>{ApiDeviceType.veepeak},
          ),
          theme,
          FakeBluetoothService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
