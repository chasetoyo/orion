import 'dart:async';

import 'package:racebox_ble/racebox_ble.dart';

/// A minimal, hand-rolled [BleConnection] and [BleBackend], for tests that
/// drive `SpringBluetoothService` against its real `connect()` contract
/// without a platform channel.
///
/// `ble_core` ships its own fakes for exactly this, in a `testing.dart` entry
/// point that neither `racebox_ble` nor `elm327_obd_bluetooth` re-exports —
/// and `ble_core` cannot be added here as a second, separately-versioned
/// dependency alongside them; see the note in `pubspec.yaml` on why it is
/// resolved only transitively. This reaches the same seam through an import
/// this app already has.
class FakeBleConnection implements BleConnection {
  FakeBleConnection({this.deviceId = 'fake-device'});

  @override
  final String deviceId;

  final StreamController<List<int>> _input =
      StreamController<List<int>>.broadcast();
  final StreamController<BleConnectionState> _state =
      StreamController<BleConnectionState>.broadcast();

  BleConnectionState _currentState = BleConnectionState.connected;

  @override
  Stream<List<int>> get input => _input.stream;

  @override
  Stream<BleConnectionState> get state async* {
    yield _currentState;
    yield* _state.stream;
  }

  @override
  BleConnectionState get currentState => _currentState;

  @override
  Future<void> write(List<int> bytes) async {}

  /// Values [readCharacteristic] returns, keyed by characteristic UUID. A
  /// characteristic with no entry is one the device does not carry, which is
  /// the ordinary case across most of the Device Information Service.
  final Map<String, List<int>> characteristicValues = <String, List<int>>{};

  /// Characteristic UUIDs [readCharacteristic] was asked for, in order, so a
  /// test can assert a reconnect did not re-read what was already cached.
  final List<String> reads = <String>[];

  @override
  Future<List<int>?> readCharacteristic({
    required String serviceUuid,
    required String characteristicUuid,
  }) async {
    reads.add(characteristicUuid);
    if (!_currentState.isConnected) {
      throw BleConnectionException('Link to $deviceId is not connected');
    }
    for (final MapEntry<String, List<int>> entry
        in characteristicValues.entries) {
      if (bleUuidEquals(entry.key, characteristicUuid)) {
        return List<int>.unmodifiable(entry.value);
      }
    }
    return null;
  }

  @override
  Future<void> disconnect() async {
    if (_currentState == BleConnectionState.disconnected) return;
    _currentState = BleConnectionState.disconnected;
    if (!_state.isClosed) _state.add(BleConnectionState.disconnected);
    await _input.close();
    await _state.close();
  }

  /// Simulates the device dropping out from under us, leaving [state] open so
  /// a listener still observes the change — exactly what a mid-transition
  /// radio drop looks like from this app's side.
  void drop() {
    if (_currentState == BleConnectionState.disconnected) return;
    _currentState = BleConnectionState.disconnected;
    _state.add(BleConnectionState.disconnected);
  }
}

/// A [BleBackend] that talks to nothing.
class FakeBleBackend implements BleBackend {
  FakeBleBackend({
    this.availabilityResult = BleAvailability.ready,
    List<BleDevice>? devices,
  }) : devices = devices ?? <BleDevice>[];

  BleAvailability availabilityResult;
  List<BleDevice> devices;

  /// Connections handed out by [connect], keyed by device id. A test can
  /// remove an entry before a second [connect] call to force a fresh one, the
  /// way a real reconnect scan+connect would hand back a new link.
  final Map<String, FakeBleConnection> connections =
      <String, FakeBleConnection>{};

  int scanCount = 0;

  @override
  Future<BleAvailability> availability() async => availabilityResult;

  @override
  Future<BleAvailability> requestPermissions() async => availabilityResult;

  @override
  Future<void> openAppSettings() async {}

  @override
  Stream<BleDevice> scan({
    DeviceProfile? profile,
    Duration timeout = const Duration(seconds: 10),
  }) async* {
    scanCount++;
    for (final BleDevice device in devices) {
      if (profile != null && !profile.matches(device)) continue;
      yield device;
    }
  }

  @override
  Future<void> stopScan() async {}

  @override
  Future<BleConnection> connect(
    String deviceId,
    DeviceProfile profile, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    return connections.putIfAbsent(
      deviceId,
      () => FakeBleConnection(deviceId: deviceId),
    );
  }

  @override
  Future<bool> removeBond(String deviceId) async => true;

  @override
  Future<void> dispose() async {}
}
