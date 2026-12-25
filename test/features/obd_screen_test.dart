import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/obd/presentation/obd_channels_screen.dart';
import 'package:orion/features/obd/presentation/obd_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/widgets/rl_button.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/scripted_http_service.dart';

Map<String, Object?> _adapterJson({String hardwareId = 'OBD-1'}) {
  return <String, Object?>{
    'id': 'device-2',
    'user_id': 'user-1',
    'device_type': 2,
    'device_name': 'My VEEPEAK',
    'mac_address': hardwareId,
  };
}

Widget _host({
  String? pairedAdapter,
  DeviceLinkState link = DeviceLinkState.disconnected,
  bool unreachable = false,
}) {
  final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
  if (pairedAdapter != null) {
    prefs.setString(pairedObdAdapterKey, pairedAdapter);
  }

  final FakeBluetoothService bluetooth = FakeBluetoothService();
  if (pairedAdapter != null && link != DeviceLinkState.disconnected) {
    bluetooth.setLink(pairedAdapter, link);
  }
  // The device actions keep the reconnect sweep alive for as long as they are
  // on screen, and the fake connects on demand — so an adapter that is meant to
  // stay down has to refuse, not merely start disconnected.
  if (pairedAdapter != null && unreachable) {
    bluetooth.connectFailures[pairedAdapter] = const BluetoothFailure(
      BluetoothFailureReason.deviceNotFound,
    );
  }

  return ProviderScope(
    overrides: <Override>[
      keyValueStoreProvider.overrideWithValue(prefs),
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <Object?>[
            if (pairedAdapter != null) _adapterJson(hardwareId: pairedAdapter),
          ],
        ]),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const ObdScreen(),
    ),
  );
}

void main() {
  testWidgets('with no adapter paired it is only the offer to pair one', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('No adapter paired'), findsOneWidget);
    expect(find.text('Pair OBD-II adapter'), findsOneWidget);
    // No card of dashes about hardware that does not exist, and no way into a
    // channel list that has nothing to poll.
    expect(find.text('Engine channels'), findsNothing);
    expect(find.text('Remove device'), findsNothing);

    // On the middle of the screen, not of the space under the header.
    final Rect mark = tester.getRect(
      find.byIcon(Icons.directions_car_rounded).last,
    );
    final Rect button = tester.getRect(find.byType(RlButton));
    // The mark sits in a 64pt disc.
    expect(
      (mark.center.dy - 32 + button.bottom) / 2,
      moreOrLessEquals(tester.view.physicalSize.height / 2, epsilon: 1),
    );
  });

  testWidgets('a paired adapter brings its card and its actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedAdapter: 'OBD-1'));
    await tester.pumpAndSettle();

    expect(find.text('OBD-II adapter'), findsOneWidget);
    expect(find.text('Engine channels'), findsOneWidget);
    expect(find.text('Device info'), findsOneWidget);
    expect(find.text('Remove device'), findsOneWidget);

    // An ELM327 runs off the car and reports no charge, so a battery cell here
    // would be a dash that never fills in.
    expect(find.text('Battery'), findsNothing);
  });

  testWidgets('the channels row carries the count and leads to the list', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedAdapter: 'OBD-1'));
    await tester.pumpAndSettle();

    // Two of two, because pairing an adapter is enough to start logging.
    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(find.text('Engine channels'));
    await tester.pumpAndSettle();

    expect(find.byType(ObdChannelsScreen), findsOneWidget);

    await tester.tap(find.text('Engine RPM'));
    await tester.pumpAndSettle();

    // Back on the screen behind it, the row has followed the change.
    Navigator.of(tester.element(find.byType(ObdChannelsScreen))).pop();
    await tester.pumpAndSettle();

    expect(find.text('1/2'), findsOneWidget);
  });

  testWidgets('the card reads the link rather than the pairing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedAdapter: 'OBD-1', unreachable: true));
    await tester.pumpAndSettle();

    expect(find.text('NOT CONNECTED'), findsOneWidget);
  });
}
