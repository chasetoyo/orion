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

  /// Everything the code under test sent, in order.
  final List<List<int>> written = <List<int>>[];

  /// Answers writes the way an ELM327 does, so a test can drive the real
  /// `Elm327Client` handshake rather than stubbing around it.
  ///
  /// Every command gets a reply terminated by the `>` prompt the client
  /// blocks on — `OK` for the AT init sequence, and `NO DATA` for a PID,
  /// which is a vehicle honestly saying it does not carry that channel. Three
  /// of those retire a channel and a poller with every channel retired ends
  /// its stream, which is the quickest way to run a session's OBD stream to
  /// its natural completion inside a test.
  bool answersAsElm327 = false;

  /// Replies to particular commands, ahead of [answersAsElm327]'s own.
  Map<String, String> elm327Replies = const <String, String>{};

  /// How many writes get an answer before the adapter goes quiet, or null for
  /// all of them.
  int? answersBeforeSilence;

  @override
  Future<void> write(List<int> bytes) async {
    written.add(List<int>.unmodifiable(bytes));
    if (!answersAsElm327) return;
    if (written.length > (answersBeforeSilence ?? written.length)) return;

    final String command = String.fromCharCodes(bytes).trim();
    final String reply =
        elm327Replies[command] ??
        (command.toUpperCase().startsWith('AT') ? 'OK' : 'NO DATA');
    // On its own turn, never inside the write: a device that answered
    // synchronously would let the poller's loop spin on the microtask queue
    // without a timer ever firing, which is the starvation `PidPoller`'s own
    // zero-duration delay exists to avoid.
    scheduleMicrotask(() {
      if (_input.isClosed) return;
      _input.add(<int>[...'\r$reply\r\r>'.codeUnits]);
    });
  }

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

  /// Everything written to a characteristic outright, in order.
  final List<({String characteristicUuid, List<int> bytes})>
  characteristicWrites = <({String characteristicUuid, List<int> bytes})>[];

  @override
  Future<void> writeCharacteristic({
    required String serviceUuid,
    required String characteristicUuid,
    required List<int> bytes,
  }) async {
    if (!_currentState.isConnected) {
      throw BleConnectionException('Link to $deviceId is not connected');
    }
    characteristicWrites.add((
      characteristicUuid: characteristicUuid,
      bytes: List<int>.unmodifiable(bytes),
    ));
  }

  /// Delivers bytes as though the device had notified them.
  void emit(List<int> bytes) => _input.add(bytes);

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

  /// Device ids whose [connect] never completes, modelling the real stall:
  /// `flutter_blue_plus` bounds the connection itself but not the service
  /// discovery or the CCCD write that follow, and either can hang on a
  /// peripheral that accepted the link and then went quiet.
  final Set<String> stalledConnects = <String>{};

  /// The one service a device carries, by device id. Absent means it accepts
  /// any profile.
  final Map<String, String> services = <String, String>{};

  int scanCount = 0;
  int connectCount = 0;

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
    connectCount++;
    final String? service = services[deviceId];
    if (service != null && !bleUuidEquals(service, profile.serviceUuid)) {
      throw BleProfileException('$deviceId does not carry ${profile.name}');
    }
    if (stalledConnects.contains(deviceId)) {
      return Completer<BleConnection>().future;
    }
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
