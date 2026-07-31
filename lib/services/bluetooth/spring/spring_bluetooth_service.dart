import 'dart:async';
import 'dart:io';

// Both packages re-export ble_core, so `hide` keeps the shared types coming
// from exactly one of them rather than ambiguously from both.
import 'package:elm327_obd_bluetooth/elm327_obd_bluetooth.dart';
import 'package:racebox_ble/racebox_ble.dart'
    show RaceBoxClient, RaceBoxData, raceBoxProfile, raceBoxSerialFrom;

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measured_acceleration.dart';
import '../../../core/units/position_fix.dart';
import '../../api/models/api_device.dart';
import '../bluetooth_service.dart';
import '../device_link.dart';
import '../discovered_device.dart';

/// [BluetoothService] backed by Spring's `ble_core`.
///
/// One of only two files permitted to import Spring — the other is
/// `bluetooth_providers.dart`, which names the backend to construct. Nothing
/// else may import `package:elm327_obd_bluetooth` or the `package:ble_core`
/// types it re-exports. Everything above it names Orion's own
/// types and its `Result`/`AppFailure` pair, so replacing Spring — or
/// swapping the BLE stack underneath it — is one new class and one line in
/// `bluetooth_providers.dart`.
class SpringBluetoothService implements BluetoothService {
  SpringBluetoothService(this._backend);

  final BleBackend _backend;

  final Map<String, DeviceLinkState> _links = <String, DeviceLinkState>{};
  final Map<String, BleConnection> _connections = <String, BleConnection>{};
  final Map<String, String> _platformIds = <String, String>{};
  final Map<String, StreamSubscription<BleConnectionState>> _linkWatchers =
      <String, StreamSubscription<BleConnectionState>>{};
  final StreamController<Map<String, DeviceLinkState>> _linkStates =
      StreamController<Map<String, DeviceLinkState>>.broadcast();

  @override
  Future<BluetoothAvailability> availability() async =>
      _toAvailability(await _backend.availability());

  @override
  Future<BluetoothAvailability> request() async =>
      _toAvailability(await _backend.requestPermissions());

  @override
  Future<void> openAppSettings() => _backend.openAppSettings();

  @override
  Stream<DiscoveredDevice> scan(ApiDeviceType type) {
    final DeviceProfile? profile = _profileFor(type);
    if (profile == null) return const Stream<DiscoveredDevice>.empty();
    return _backend
        .scan(profile: profile)
        .map(
          (BleDevice device) => DiscoveredDevice(
            platformId: device.id,
            name: device.name,
            rssi: device.rssi,
            type: type,
          ),
        );
  }

  @override
  Future<Result<VerifiedDevice>> verify(DiscoveredDevice device) async {
    final DeviceProfile? profile = _profileFor(device.type);
    if (profile == null) {
      return const Err<VerifiedDevice>(
        BluetoothFailure(BluetoothFailureReason.unsupported),
      );
    }

    _setLink(device.platformId, DeviceLinkState.connecting);
    try {
      final BleConnection connection = await _backend.connect(
        device.platformId,
        profile,
      );

      final (String hardwareId, DeviceIdentitySource source) = _resolveIdentity(
        device,
      );

      _connections[hardwareId] = connection;
      _platformIds[hardwareId] = device.platformId;
      _links.remove(device.platformId);
      _setLink(hardwareId, DeviceLinkState.connected);
      _watchLink(hardwareId, connection);

      return Ok<VerifiedDevice>(
        VerifiedDevice(
          platformId: device.platformId,
          hardwareId: hardwareId,
          name: device.displayName,
          type: device.type,
          identitySource: source,
        ),
      );
    } on BleException catch (error, stackTrace) {
      _setLink(device.platformId, DeviceLinkState.disconnected);
      _links.remove(device.platformId);
      _publish();
      return Err<VerifiedDevice>(_toFailure(error, stackTrace: stackTrace));
    } catch (error, stackTrace) {
      _setLink(device.platformId, DeviceLinkState.disconnected);
      _links.remove(device.platformId);
      _publish();
      return Err<VerifiedDevice>(
        BluetoothFailure(
          BluetoothFailureReason.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Stream<PositionFix> raceBoxFixes(String hardwareId) async* {
    // Scan rather than reconnect by a remembered handle: the platform id is
    // not stable on iOS, and a scan also proves the device is actually here
    // before a session starts depending on it.
    final BleDevice? found = await _findRaceBox(hardwareId);
    if (found == null) {
      throw const BluetoothFailure(BluetoothFailureReason.connectionFailed);
    }

    final RaceBoxClient client = RaceBoxClient(
      backend: _backend,
      deviceId: found.id,
    );
    _setLink(hardwareId, DeviceLinkState.connecting);

    try {
      await client.connect();
      _platformIds[hardwareId] = found.id;
      _setLink(hardwareId, DeviceLinkState.connected);

      await for (final RaceBoxData reading in client.data) {
        // The device's own verdict on its solution. Recording a position it
        // has disowned would put the car somewhere it never was.
        if (!reading.hasValidPosition) continue;
        yield _toPositionFix(reading);
      }
    } finally {
      _links.remove(hardwareId);
      _platformIds.remove(hardwareId);
      _publish();
      await client.dispose();
    }
  }

  Future<BleDevice?> _findRaceBox(String hardwareId) async {
    try {
      await for (final BleDevice device in _backend.scan(
        profile: raceBoxProfile,
        timeout: _raceBoxScanTimeout,
      )) {
        final String? serial = raceBoxSerialFrom(device.name);
        if (serial != null && 'RACEBOX-$serial' == hardwareId) return device;
      }
    } on BleException {
      return null;
    }
    return null;
  }

  /// Long enough for a device that is powered on but was advertising slowly,
  /// short enough that a driver who left it at home is not held at the start
  /// line indefinitely.
  static const Duration _raceBoxScanTimeout = Duration(seconds: 12);

  static PositionFix _toPositionFix(RaceBoxData reading) {
    return PositionFix(
      position: GeoPoint(
        latitude: reading.latitude,
        longitude: reading.longitude,
      ),
      // The device's clock, not the phone's. It is GNSS-disciplined, and it
      // is what makes 25 Hz samples evenly spaced rather than jittered by
      // however long the BLE stack sat on a notification.
      timestamp: reading.timestampUtc ?? DateTime.now().toUtc(),
      accuracyM: reading.horizontalAccuracyM,
      // MSL rather than WGS: it is the figure that matches a map, and the one
      // an exported data file is expected to carry.
      altitudeM: reading.mslAltitudeM,
      speedMph: reading.speedMph,
      heading: reading.headingDegrees,
      acceleration: MeasuredAcceleration(
        longitudinalG: reading.gForceX,
        lateralG: reading.gForceY,
        verticalG: reading.gForceZ,
      ),
    );
  }

  @override
  Future<void> disconnect(String hardwareId) async {
    await _linkWatchers.remove(hardwareId)?.cancel();
    await _connections.remove(hardwareId)?.disconnect();
    _platformIds.remove(hardwareId);
    _links.remove(hardwareId);
    _publish();
  }

  @override
  Future<bool> forget(String hardwareId) async {
    // Capture the platform handle before disconnect drops the mapping: a bond
    // is keyed by the platform's id, not by ours.
    final String? platformId = _platformIds[hardwareId];
    await disconnect(hardwareId);

    // Nothing to bond against if we never learned the platform handle, which
    // is the case for a device paired in an earlier app run and not yet seen
    // again. Reporting false is right — we did not clear a bond.
    if (platformId == null) return false;
    if (!Platform.isAndroid) return false;
    return _backend.removeBond(platformId);
  }

  @override
  Stream<Map<String, DeviceLinkState>> linkStates() async* {
    yield currentLinkStates;
    yield* _linkStates.stream;
  }

  @override
  Map<String, DeviceLinkState> get currentLinkStates =>
      Map<String, DeviceLinkState>.unmodifiable(_links);

  @override
  Future<void> dispose() async {
    for (final StreamSubscription<BleConnectionState> watcher
        in _linkWatchers.values) {
      await watcher.cancel();
    }
    _linkWatchers.clear();
    for (final BleConnection connection in _connections.values) {
      await connection.disconnect();
    }
    _connections.clear();
    _platformIds.clear();
    _links.clear();
    await _backend.dispose();
    await _linkStates.close();
  }

  /// Follows a link so a mid-drive dropout reaches the card rather than
  /// leaving it showing a connection that died twenty minutes ago.
  void _watchLink(String hardwareId, BleConnection connection) {
    _linkWatchers[hardwareId] = connection.state.listen((
      BleConnectionState state,
    ) {
      if (state == BleConnectionState.disconnected) {
        _linkWatchers.remove(hardwareId)?.cancel();
        _connections.remove(hardwareId);
        _links.remove(hardwareId);
        _publish();
        return;
      }
      _setLink(hardwareId, _toLinkState(state));
    });
  }

  /// Resolves the identifier this device will be recorded under.
  ///
  /// The ladder, in order:
  ///
  /// 1. An identifier the **device** published. Identical on both platforms,
  ///    so a device that offers one can never be claimed twice.
  /// 2. Android's `remoteId`, which is the hardware MAC.
  /// 3. iOS's Core Bluetooth UUID, which is not derived from the peripheral
  ///    at all and is therefore the last resort.
  ///
  /// Only rung 1 is device-specific, so it lives with the device family; a
  /// RaceBox publishes its serial in the advertised name, while a generic
  /// ELM327 clone publishes nothing and falls straight through.
  (String, DeviceIdentitySource) _resolveIdentity(DiscoveredDevice device) {
    final String? reported = _deviceReportedId(device);
    if (reported != null) {
      return (reported, DeviceIdentitySource.deviceReported);
    }
    if (Platform.isAndroid) {
      return (
        device.platformId.toUpperCase(),
        DeviceIdentitySource.platformMacAddress,
      );
    }
    return (
      device.platformId.toUpperCase(),
      DeviceIdentitySource.platformOpaqueId,
    );
  }

  /// An identifier the device advertises about itself, or null.
  ///
  /// Only RaceBox does this today, in its advertised name — `RaceBox Mini
  /// 3241059358`. The pattern itself belongs to `racebox_ble`, which also
  /// uses it to filter the scan; duplicating it here would let the two drift
  /// and leave a device discoverable but unidentifiable.
  ///
  /// This is the rung of the ladder that makes RaceBox immune to the
  /// iOS/Android identity split: a serial the device published resolves the
  /// same on both platforms, where a platform handle does not.
  String? _deviceReportedId(DiscoveredDevice device) {
    if (device.type != ApiDeviceType.raceBoxMini) return null;
    final String? serial = raceBoxSerialFrom(device.name);
    return serial == null ? null : 'RACEBOX-$serial';
  }

  DeviceProfile? _profileFor(ApiDeviceType type) => switch (type) {
    ApiDeviceType.veepeak => elm327Profile,
    ApiDeviceType.raceBoxMini => raceBoxProfile,
    ApiDeviceType.unknown => null,
  };

  void _setLink(String key, DeviceLinkState state) {
    if (_links[key] == state) return;
    _links[key] = state;
    _publish();
  }

  void _publish() {
    if (_linkStates.isClosed) return;
    _linkStates.add(currentLinkStates);
  }

  static DeviceLinkState _toLinkState(BleConnectionState state) =>
      switch (state) {
        BleConnectionState.connected => DeviceLinkState.connected,
        BleConnectionState.connecting => DeviceLinkState.connecting,
        BleConnectionState.disconnected => DeviceLinkState.disconnected,
      };

  static BluetoothAvailability _toAvailability(BleAvailability availability) =>
      switch (availability) {
        BleAvailability.ready => BluetoothAvailability.ready,
        BleAvailability.denied => BluetoothAvailability.denied,
        BleAvailability.deniedForever => BluetoothAvailability.deniedForever,
        BleAvailability.adapterOff => BluetoothAvailability.adapterOff,
        BleAvailability.unsupported => BluetoothAvailability.unsupported,
      };

  /// Maps `ble_core`'s exceptions onto the app's neutral failure type, the
  /// same way provider error codes are mapped at the auth boundary.
  static BluetoothFailure _toFailure(
    BleException error, {
    StackTrace? stackTrace,
  }) {
    final BluetoothFailureReason reason = switch (error) {
      BleUnavailableException() => BluetoothFailureReason.permissionDenied,
      BleProfileException() => BluetoothFailureReason.wrongDevice,
      BleConnectionException() ||
      BleTimeoutException() => BluetoothFailureReason.connectionFailed,
      _ => BluetoothFailureReason.unknown,
    };
    return BluetoothFailure(reason, cause: error, stackTrace: stackTrace);
  }
}
