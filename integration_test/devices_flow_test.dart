import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/devices/presentation/device_detail_screen.dart';
import 'package:orion/features/devices/presentation/device_kind_screen.dart';
import 'package:orion/features/devices/presentation/devices_screen.dart';
import 'package:orion/features/devices/presentation/pairing_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/http/http_service.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_signal_strength.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_bluetooth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import '../test/support/scripted_http_service.dart';
import 'support/live_server.dart';

/// The devices list and the pairing flow, driven against a mock radio — no
/// Bluetooth hardware is needed. Screenshots land in `$SCREENSHOT_DIR` when
/// run through `flutter drive`.
///
/// A real [HttpService] would answer the list, the create and the delete from
/// one table; [_DevicesBackend] does the same from memory so a pair really does
/// make a card appear and a removal really does take it away.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeBluetoothService radio;
  late _DevicesBackend backend;

  const DiscoveredDevice obdNear = DiscoveredDevice(
    platformId: 'a4:c1:38:2f:9e:01',
    name: 'OBDII',
    rssi: -52,
    type: ApiDeviceType.veepeak,
  );
  const DiscoveredDevice obdFar = DiscoveredDevice(
    platformId: 'a4:c1:38:2f:9e:02',
    name: 'VEEPEAK',
    rssi: -71,
    type: ApiDeviceType.veepeak,
  );
  const DiscoveredDevice raceBox = DiscoveredDevice(
    platformId: 'rb:00:11:22:33:44',
    name: 'RaceBox Mini 1234567890',
    rssi: -48,
    type: ApiDeviceType.raceBoxMini,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await binding.takeScreenshot(name);
  }

  /// Opens Devices from the drawer, the way a driver reaches it.
  Future<void> launch(
    WidgetTester tester, {
    List<Map<String, Object?>> paired = const <Map<String, Object?>>[],
    BluetoothAvailability availability = BluetoothAvailability.ready,
  }) async {
    radio = FakeBluetoothService(
      availabilityResult: availability,
      scanResults: <DiscoveredDevice>[obdNear, obdFar, raceBox],
    );
    backend = _DevicesBackend(paired);
    await pumpOrionApp(
      tester,
      mock: <Override>[
        authServiceProvider.overrideWithValue(
          FakeAuthService(
            initialUser: const AuthUser(
              id: 'uid-1',
              email: 'chase@example.com',
              displayName: 'Chase Toyo',
              isEmailVerified: true,
            ),
          ),
        ),
        httpServiceProvider.overrideWithValue(backend),
        bluetoothServiceProvider.overrideWithValue(radio),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      ],
      always: <Override>[
        locationServiceProvider.overrideWithValue(FakeLocationService()),
      ],
    );
    await binding.convertFlutterSurfaceToImage();
    expect(find.byType(HomeShell), findsOneWidget);

    await tester.tap(find.byType(RlAvatar).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devices'));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.byType(DevicesScreen), findsOneWidget);
  }

  testWidgets('empty list invites the first pairing', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await shot(tester, 'devices_01_empty');

    expect(find.text('No devices paired'), findsOneWidget);
    expect(find.text('Add device'), findsOneWidget);
    // One affordance for one action: the empty state's button, no FAB too.
    expect(find.text('Swipe a device to remove it'), findsNothing);
  });

  testWidgets('pairing an OBD-II adapter ends on its card', (
    WidgetTester tester,
  ) async {
    await launch(tester);

    await tester.tap(find.text('Add device'));
    await shot(tester, 'devices_02_kind');
    expect(find.byType(DeviceKindScreen), findsOneWidget);
    expect(find.text('What are you pairing?'), findsOneWidget);
    expect(find.text('RaceBox Mini'), findsOneWidget);
    expect(find.text('VEEPEAK'), findsOneWidget);
    // Hardware on the way is listed and inert.
    expect(find.text('RaceBox Micro'), findsOneWidget);
    expect(
      find.text('Support for this device is coming soon.'),
      findsOneWidget,
    );
    await tester.tap(find.text('RaceBox Micro'));
    await tester.pumpAndSettle();
    expect(find.byType(PairingScreen), findsNothing);

    await tester.tap(find.text('VEEPEAK'));
    await shot(tester, 'devices_03_scan');
    expect(find.byType(PairingScreen), findsOneWidget);
    expect(radio.scanCount, 1);
    // Only the type that was asked for is offered.
    expect(find.text('OBDII'), findsOneWidget);
    expect(find.text('RaceBox Mini 1234567890'), findsNothing);
    expect(find.text('Scan finished'), findsOneWidget);
    // Signal is both a figure and bars: the strongest advertiser first.
    expect(find.text('-52 dBm'), findsOneWidget);
    expect(find.text('-71 dBm'), findsOneWidget);
    expect(find.byType(RlSignalStrength), findsNWidgets(2));

    await tester.tap(find.text('OBDII'));
    await tester.pumpAndSettle();

    // Pairing pops both pushed screens: straight back to the list.
    expect(find.byType(PairingScreen), findsNothing);
    expect(find.byType(DeviceKindScreen), findsNothing);
    expect(find.byType(DevicesScreen), findsOneWidget);
    expect(backend.created, hasLength(1));
    expect(find.text('VEEPEAK'), findsOneWidget);
    await shot(tester, 'devices_04_paired');
  });

  testWidgets('a type already paired is greyed out and cannot be picked', (
    WidgetTester tester,
  ) async {
    await launch(tester, paired: <Map<String, Object?>>[_veepeakJson]);
    radio.setLink(
      _veepeakJson['mac_address']! as String,
      DeviceLinkState.connected,
    );

    // The FAB is the list's one add affordance once there is a card.
    await tester.tap(find.text('Add device'));
    await shot(tester, 'devices_05_kind_one_paired');

    expect(find.text('Already paired'), findsOneWidget);
    await tester.tap(find.text('VEEPEAK'));
    await tester.pumpAndSettle();
    expect(find.byType(PairingScreen), findsNothing);
  });

  testWidgets('Bluetooth off explains itself and keeps the list', (
    WidgetTester tester,
  ) async {
    await launch(tester, availability: BluetoothAvailability.adapterOff);

    await tester.tap(find.text('Add device'));
    await shot(tester, 'devices_06_bluetooth_off');

    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(find.byType(DeviceKindScreen), findsNothing);
    expect(radio.scanCount, 0);

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(radio.openSettingsCount, 1);
    expect(find.byType(DevicesScreen), findsOneWidget);
  });

  testWidgets('the list reads link and charge, and a device can be removed', (
    WidgetTester tester,
  ) async {
    await launch(
      tester,
      paired: <Map<String, Object?>>[_raceBoxJson, _veepeakJson],
    );
    radio
      ..setLink(
        _raceBoxJson['mac_address']! as String,
        DeviceLinkState.connected,
      )
      ..setBattery(
        _raceBoxJson['mac_address']! as String,
        const DeviceBattery(percent: 82, isCharging: false),
      );
    await shot(tester, 'devices_07_list');

    expect(find.text('RaceBox Mini'), findsOneWidget);
    expect(find.text('VEEPEAK'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('82%'), findsOneWidget);
    expect(find.text('Swipe a device to remove it'), findsOneWidget);

    await tester.tap(find.text('VEEPEAK'));
    await shot(tester, 'devices_08_detail');
    expect(find.byType(DeviceDetailScreen), findsOneWidget);
    expect(find.text('Device info'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Pair again'), findsOneWidget);

    await tester.tap(find.text('Remove device'));
    await shot(tester, 'devices_09_remove_sheet');
    expect(find.text('Remove this device?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(DeviceDetailScreen), findsOneWidget);
    expect(backend.deleted, isEmpty);

    await tester.tap(find.text('Remove device'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    // Removing leaves the detail screen: the device it described is gone.
    expect(find.byType(DeviceDetailScreen), findsNothing);
    expect(backend.deleted, <String>['device-2']);
    expect(find.text('VEEPEAK'), findsNothing);
    expect(find.text('RaceBox Mini'), findsOneWidget);
    await shot(tester, 'devices_10_after_remove');
  });

  testWidgets('Pair again unpairs, then scans for the same kind', (
    WidgetTester tester,
  ) async {
    await launch(tester, paired: <Map<String, Object?>>[_veepeakJson]);

    await tester.tap(find.text('VEEPEAK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pair again'));
    await shot(tester, 'devices_11_pair_again_sheet');
    expect(find.text('Pair this device again?'), findsOneWidget);

    // Backing out changes nothing.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(backend.deleted, isEmpty);

    await tester.tap(find.text('Pair again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unpair and scan'));
    await tester.pumpAndSettle();

    expect(backend.deleted, <String>['device-2']);
    expect(find.byType(PairingScreen), findsOneWidget);
    expect(radio.scanCount, 1);

    await tester.tap(find.text('OBDII'));
    await tester.pumpAndSettle();

    // Paired again: back on the list with the card restored.
    expect(find.byType(DevicesScreen), findsOneWidget);
    expect(backend.created, hasLength(1));
    expect(find.text('VEEPEAK'), findsOneWidget);
  });
}

const Map<String, Object?> _raceBoxJson = <String, Object?>{
  'id': 'device-1',
  'user_id': 'user-uuid',
  'device_type': 1,
  'device_name': 'RaceBox Mini 1234567890',
  'mac_address': 'RB:00:11:22:33:44',
};

const Map<String, Object?> _veepeakJson = <String, Object?>{
  'id': 'device-2',
  'user_id': 'user-uuid',
  'device_type': 2,
  'device_name': 'OBDII',
  'mac_address': 'A4:C1:38:2F:9E:01',
};

/// Perseus's device routes, held in memory. Everything else is answered the
/// way the other integration tests answer it.
class _DevicesBackend extends ScriptedHttpService {
  _DevicesBackend(List<Map<String, Object?>> initial)
    : _devices = <Map<String, Object?>>[...initial],
      super(
        <Object?>[],
        routes: <String, Object?>{
          ApiEndpoints.currentUser: <String, Object?>{
            'id': 'user-uuid',
            'firebase_auth_id': 'uid-1',
          },
          ApiEndpoints.tracks: <String, Object?>{},
          ApiEndpoints.sessions: <String, Object?>{},
          ApiEndpoints.sessionChanges: <String, Object?>{},
        },
      );

  final List<Map<String, Object?>> _devices;
  final List<Object?> created = <Object?>[];
  final List<String> deleted = <String>[];

  @override
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) {
    if (path == ApiEndpoints.devices) {
      return Future<Result<T>>.value(
        Ok<T>(decode(<Map<String, Object?>>[..._devices])),
      );
    }
    return super.get<T>(path, decode: decode, query: query);
  }

  @override
  Future<Result<T>> post<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) {
    if (path == ApiEndpoints.devices) {
      created.add(body);
      final Map<String, Object?> row = <String, Object?>{
        'id': 'device-${_devices.length + 10}',
        'user_id': 'user-uuid',
        ...(body! as Map<String, Object?>),
      };
      _devices.add(row);
      return Future<Result<T>>.value(Ok<T>(decode(row)));
    }
    return super.post<T>(path, decode: decode, body: body, query: query);
  }

  @override
  Future<Result<T>> delete<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) {
    final String id = path.split('/').last;
    if (_devices.any((Map<String, Object?> d) => d['id'] == id)) {
      deleted.add(id);
      _devices.removeWhere((Map<String, Object?> d) => d['id'] == id);
      return Future<Result<T>>.value(Ok<T>(decode(null)));
    }
    return super.delete<T>(path, decode: decode, body: body, query: query);
  }
}
