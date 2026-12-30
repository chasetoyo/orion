import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/devices/presentation/add_gps_device_screen.dart';
import 'package:orion/features/devices/presentation/pairing_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/ready_tile.dart';
import 'package:orion/features/obd/presentation/obd_screen.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/http/http_service.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/widgets/rl_icon_button.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_bluetooth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import '../test/support/scripted_http_service.dart';
import 'support/live_server.dart';

/// The GPS and OBD-II pages and the pairing flows behind them, driven against a
/// mock radio — no Bluetooth hardware is needed. Screenshots land in
/// `$SCREENSHOT_DIR` when run through `flutter drive`.
///
/// A real [HttpService] would answer the list, the create and the delete from
/// one table; [_DevicesBackend] does the same from memory so a pair really does
/// take and a removal really does take it away.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeBluetoothService radio;
  late _DevicesBackend backend;

  const DiscoveredDevice adapter = DiscoveredDevice(
    platformId: 'a4:c1:38:2f:9e:01',
    name: 'OBDII',
    rssi: -52,
    type: ApiDeviceType.veepeak,
  );
  const DiscoveredDevice unknownAdapter = DiscoveredDevice(
    platformId: 'a4:c1:38:2f:9e:02',
    name: 'HM-10',
    rssi: -61,
    type: ApiDeviceType.veepeak,
  );
  const DiscoveredDevice earbuds = DiscoveredDevice(
    platformId: 'a4:c1:38:2f:9e:03',
    name: 'Earbuds',
    rssi: -45,
    type: ApiDeviceType.veepeak,
  );
  const DiscoveredDevice raceBox = DiscoveredDevice(
    platformId: 'rb:00:11:22:33:44',
    name: 'RaceBox Mini S 1234567890',
    rssi: -48,
    type: ApiDeviceType.raceBoxMini,
  );
  const DiscoveredDevice dragy = DiscoveredDevice(
    platformId: 'd7:00:11:22:33:44',
    name: 'DRG70-204518',
    rssi: -50,
    type: ApiDeviceType.dragy,
  );

  /// A bounded wait, not `pumpAndSettle`: a device that is connecting or has no
  /// fix pulses its dot for as long as that lasts, and never settles.
  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await binding.takeScreenshot(name);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Finder tile(int index) => find.byType(ReadyTile).at(index);
  Finder inTile(int index, String text) =>
      find.descendant(of: tile(index), matching: find.text(text));

  /// Lands on the timer, whose two rows are the way in to both pages.
  Future<void> launch(
    WidgetTester tester, {
    List<Map<String, Object?>> paired = const <Map<String, Object?>>[],
    BluetoothAvailability availability = BluetoothAvailability.ready,
    Set<String> unreachable = const <String>{},
  }) async {
    radio =
        FakeBluetoothService(
            availabilityResult: availability,
            scanResults: <DiscoveredDevice>[adapter, raceBox, dragy],
          )
          ..otherDevices = <DiscoveredDevice>[unknownAdapter, earbuds]
          ..gpsOpen = () => _fixes(accuracyM: 1, satellites: 18);
    for (final String id in unreachable) {
      radio.connectFailures[id] = const BluetoothFailure(
        BluetoothFailureReason.deviceNotFound,
      );
    }
    backend = _DevicesBackend(paired);
    // What a phone that paired these earlier would still remember.
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await store.setString('lapTimer.trackConfigId', 'summit-club');
    for (final ApiDevice device in paired.map(ApiDevice.fromJson)) {
      if (device.deviceType.isGps) {
        await rememberPairedGpsDevice(
          store,
          PairedGpsDevice(
            hardwareId: device.hardwareId,
            type: device.deviceType,
            name: device.deviceName,
          ),
        );
      } else {
        await store.setString(pairedObdAdapterKey, device.hardwareId);
      }
    }
    await pumpOrionApp(
      tester,
      mock: <Override>[
        authServiceProvider.overrideWithValue(
          FakeAuthService(
            initialUser: const AuthUser(
              id: 'uid-1',
              email: 'driver@example.com',
              displayName: 'Test Driver',
              isEmailVerified: true,
            ),
          ),
        ),
        httpServiceProvider.overrideWithValue(backend),
        bluetoothServiceProvider.overrideWithValue(radio),
        keyValueStoreProvider.overrideWithValue(store),
        trackStoreProvider.overrideWithValue(
          FakeTrackStore(<StoredTrack>[_summit]),
        ),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      ],
      always: <Override>[
        locationServiceProvider.overrideWithValue(
          FakeLocationService(fixes: _fixes(accuracyM: 4)),
        ),
      ],
    );
    await binding.convertFlutterSurfaceToImage();
    await settle(tester);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(ReadyTile), findsNWidgets(2));
  }

  testWidgets('pairing a Dragy from the timer makes it the source', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    expect(inTile(0, 'Phone GPS'), findsOneWidget);
    expect(inTile(1, 'Not paired'), findsOneWidget);
    await shot(tester, 'devices_01_timer_unpaired');

    await tap(tester, tile(0));
    expect(find.byType(GpsSourceSettingsScreen), findsOneWidget);
    await tap(tester, find.text('GPS device'));
    expect(find.text('No GPS device paired'), findsOneWidget);
    await shot(tester, 'devices_02_gps_unpaired');

    await tap(tester, find.text('Pair a GPS device'));
    expect(find.byType(AddGpsDeviceScreen), findsOneWidget);
    await shot(tester, 'devices_03_add_gps');

    await tap(tester, find.text('Dragy'));
    expect(find.byType(PairingScreen), findsOneWidget);
    expect(find.text('Pair Dragy'), findsOneWidget);
    // Only the make that was asked for, and no way to list the rest.
    expect(find.text('DRG70-204518'), findsOneWidget);
    expect(find.text('RaceBox Mini S 1234567890'), findsNothing);
    expect(find.text('Show all devices'), findsNothing);
    await shot(tester, 'devices_04_scan_dragy');

    await tap(tester, find.text('DRG70-204518'));

    // One motion back to the GPS page, already recording from it.
    expect(find.byType(PairingScreen), findsNothing);
    expect(find.byType(AddGpsDeviceScreen), findsNothing);
    expect(find.byType(GpsSourceSettingsScreen), findsOneWidget);
    expect(find.text('10 Hz · In use'), findsOneWidget);
    expect(find.text('Remove device'), findsOneWidget);
    expect((backend.created.single! as Map<String, Object?>)['device_type'], 3);
    await shot(tester, 'devices_05_dragy_paired');

    await tap(tester, find.byType(RlIconButton).first);
    expect(inTile(0, 'Dragy'), findsOneWidget);
    await shot(tester, 'devices_06_timer_dragy');
  });

  testWidgets('a RaceBox can stand aside for the phone, and be removed', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await tap(tester, tile(0));
    await tap(tester, find.text('GPS device'));
    await tap(tester, find.text('Pair a GPS device'));
    await tap(tester, find.text('RaceBox'));
    expect(find.text('Pair RaceBox'), findsOneWidget);
    await tap(tester, find.text('RaceBox Mini S 1234567890'));
    expect(find.text('25 Hz · In use'), findsOneWidget);
    expect(find.text('RaceBox Mini S'), findsWidgets);

    await tap(tester, find.text('Phone GPS'));
    await tap(tester, find.text('Use phone GPS'));
    expect(find.text('1 Hz · In use'), findsOneWidget);
    expect(find.text('25 Hz'), findsOneWidget);
    await shot(tester, 'devices_07_phone_in_use');

    await tap(tester, find.text('RaceBox Mini S').first);
    await tap(tester, find.text('Use RaceBox Mini S'));
    expect(find.text('25 Hz · In use'), findsOneWidget);

    await tap(tester, find.text('Remove device'));
    await shot(tester, 'devices_08_remove_sheet');
    await tap(tester, find.text('Cancel'));
    expect(backend.deleted, isEmpty);

    await tap(tester, find.text('Remove device'));
    await tap(tester, find.text('Remove'));
    expect(backend.deleted, hasLength(1));
    expect(find.text('Remove device'), findsNothing);

    await tap(tester, find.byType(RlIconButton).first);
    expect(inTile(0, 'Phone GPS'), findsOneWidget);
  });

  testWidgets('an adapter is found by name, or in the full list', (
    WidgetTester tester,
  ) async {
    await launch(tester);
    await tap(tester, tile(1));
    expect(find.byType(ObdScreen), findsOneWidget);
    expect(find.text('No adapter paired'), findsOneWidget);
    await shot(tester, 'devices_09_obd_unpaired');

    // Straight to the scan: there is no make to ask about.
    await tap(tester, find.text('Pair OBD-II adapter'));
    expect(find.byType(PairingScreen), findsOneWidget);
    expect(find.text('OBDII'), findsOneWidget);
    expect(find.text('HM-10'), findsNothing);
    await shot(tester, 'devices_10_scan_adapter');

    await tap(tester, find.text('Show all devices'));
    expect(find.text('HM-10'), findsOneWidget);
    expect(find.text('Earbuds'), findsOneWidget);

    radio.verifyResult = (DiscoveredDevice device) =>
        Err<VerifiedDevice>(NotAnObdAdapterFailure(device.displayName));
    await tap(tester, find.text('Earbuds'));
    expect(
      find.text('Earbuds didn’t answer as an OBD-II adapter.'),
      findsOneWidget,
    );
    expect(backend.created, isEmpty);
    await shot(tester, 'devices_11_not_an_adapter');

    radio.verifyResult = null;
    await tap(tester, find.text('HM-10'));
    expect(find.byType(PairingScreen), findsNothing);
    expect(find.byType(ObdScreen), findsOneWidget);
    expect(find.text('OBD-II adapter'), findsOneWidget);
    expect(find.text('Engine channels'), findsOneWidget);
    expect(backend.created, hasLength(1));
    await shot(tester, 'devices_12_obd_paired');

    await tap(tester, find.byType(RlIconButton).first);
    expect(inTile(1, 'OBD-II adapter'), findsOneWidget);
  });

  testWidgets('paired hardware that is not answering says so on both pages', (
    WidgetTester tester,
  ) async {
    await launch(
      tester,
      paired: <Map<String, Object?>>[_raceBoxJson, _adapterJson],
      unreachable: <String>{
        _raceBoxJson['mac_address']! as String,
        _adapterJson['mac_address']! as String,
      },
    );
    await shot(tester, 'devices_13_timer_disconnected');
    expect(inTile(0, 'RaceBox Mini'), findsOneWidget);
    expect(inTile(1, 'OBD-II adapter'), findsOneWidget);

    await tap(tester, tile(0));
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    await shot(tester, 'devices_14_gps_disconnected');
    await tap(tester, find.byType(RlIconButton).first);

    await tap(tester, tile(1));
    expect(find.text('Connect'), findsOneWidget);
    await shot(tester, 'devices_15_obd_disconnected');
  });

  testWidgets('Bluetooth off explains itself before any scan', (
    WidgetTester tester,
  ) async {
    await launch(tester, availability: BluetoothAvailability.adapterOff);

    await tap(tester, tile(1));
    await tap(tester, find.text('Pair OBD-II adapter'));
    await shot(tester, 'devices_16_bluetooth_off');

    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(find.byType(PairingScreen), findsNothing);
    expect(radio.scanCount, 0);

    await tap(tester, find.text('Open settings'));
    expect(radio.openSettingsCount, 1);
    expect(find.byType(ObdScreen), findsOneWidget);
  });
}

/// A receiver with a fix, for as long as anyone is listening.
Stream<PositionFix> _fixes({required double accuracyM, int? satellites}) =>
    Stream<PositionFix>.multi((MultiStreamController<PositionFix> listener) {
      void send() => listener.add(
        PositionFix(
          position: const GeoPoint(latitude: 39.1, longitude: -77.9),
          timestamp: DateTime.now().toUtc(),
          accuracyM: accuracyM,
          satellites: satellites,
        ),
      );
      send();
      final Timer timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => send(),
      );
      listener.onCancel = timer.cancel;
    });

/// The timer shows its device rows once there is a track to time.
final StoredTrack _summit = storedTrack(
  id: 'summit',
  name: 'Summit Point',
  configs: const <StoredTrackConfig>[
    StoredTrackConfig(
      id: 'summit-club',
      trackId: 'summit',
      name: 'Club',
      isDefault: true,
      official: true,
      corners: '[[39.1,-77.9],[39.2,-77.95],[39.15,-77.8]]',
      startLine: '[39.1,-77.9,39.11,-77.91]',
    ),
  ],
);

const Map<String, Object?> _raceBoxJson = <String, Object?>{
  'id': 'device-1',
  'user_id': 'user-uuid',
  'device_type': 1,
  'device_name': 'RaceBox Mini 1234567890',
  'mac_address': 'RB:00:11:22:33:44',
};

const Map<String, Object?> _adapterJson = <String, Object?>{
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
    String? contentType,
    SendProgress? onSendProgress,
    bool gzipBody = false,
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
