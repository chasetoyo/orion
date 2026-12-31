import 'dart:async';

import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_battery.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/device_information.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/bluetooth/discovered_device.dart';
import 'package:orion/services/obd/obd_channel.dart';
import 'package:orion/services/obd/obd_snapshot.dart';

/// A [BluetoothService] a test drives by hand.
///
/// Never touches a platform channel, so widget tests can pump the devices
/// screen without a radio — and, more importantly, can make `verify` fail on
/// demand, which is the branch the pairing flow exists to protect.
class FakeBluetoothService implements BluetoothService {
  FakeBluetoothService({
    this.availabilityResult = BluetoothAvailability.ready,
    this.requestResult,
    List<DiscoveredDevice>? scanResults,
  }) : scanResults = scanResults ?? <DiscoveredDevice>[];

  BluetoothAvailability availabilityResult;
  BluetoothAvailability? requestResult;

  /// Emitted in order by [scan], then the stream closes.
  List<DiscoveredDevice> scanResults;

  /// Emitted after [scanResults], and only by a scan that shows everything.
  List<DiscoveredDevice> otherDevices = <DiscoveredDevice>[];

  /// Overrides what [verify] returns. Defaults to succeeding with a device
  /// identified by its platform id.
  Result<VerifiedDevice> Function(DiscoveredDevice device)? verifyResult;

  /// What [forget] reports — false models iOS, where no bond API exists.
  bool bondRemovalSupported = true;

  final List<String> disconnected = <String>[];
  final List<String> forgotten = <String>[];
  int scanCount = 0;
  int openSettingsCount = 0;
  int requestCount = 0;
  bool disposed = false;

  final Map<String, DeviceLinkState> _links = <String, DeviceLinkState>{};
  final StreamController<Map<String, DeviceLinkState>> _linkStates =
      StreamController<Map<String, DeviceLinkState>>.broadcast();

  final Map<String, DeviceBattery> _batteries = <String, DeviceBattery>{};
  final StreamController<Map<String, DeviceBattery>> _batteryStates =
      StreamController<Map<String, DeviceBattery>>.broadcast();

  final Map<String, DeviceGpsSignal> _gpsSignals = <String, DeviceGpsSignal>{};
  final StreamController<Map<String, DeviceGpsSignal>> _gpsSignalStates =
      StreamController<Map<String, DeviceGpsSignal>>.broadcast();

  final Map<String, DeviceInformation> _deviceInformation =
      <String, DeviceInformation>{};
  final StreamController<Map<String, DeviceInformation>>
  _deviceInformationStates =
      StreamController<Map<String, DeviceInformation>>.broadcast();

  @override
  Future<BluetoothAvailability> availability() async => availabilityResult;

  @override
  Future<BluetoothAvailability> request() async {
    requestCount++;
    return requestResult ?? availabilityResult;
  }

  @override
  Future<void> openAppSettings() async => openSettingsCount++;

  /// Completed by the test to end an in-flight [scan], so a widget test can
  /// assert on what a live scan looks like.
  Completer<void>? scanGate;

  @override
  Stream<DiscoveredDevice> scan(
    ApiDeviceType type, {
    bool showAll = false,
  }) async* {
    scanCount++;
    await scanGate?.future;
    for (final DiscoveredDevice device in <DiscoveredDevice>[
      ...scanResults,
      if (showAll) ...otherDevices,
    ]) {
      if (device.type != type) continue;
      yield device;
    }
  }

  @override
  Future<Result<VerifiedDevice>> verify(DiscoveredDevice device) async {
    final Result<VerifiedDevice> result =
        verifyResult?.call(device) ??
        Ok<VerifiedDevice>(
          VerifiedDevice(
            platformId: device.platformId,
            hardwareId: device.platformId.toUpperCase(),
            name: device.displayName,
            type: device.type,
            identitySource: DeviceIdentitySource.platformMacAddress,
          ),
        );
    if (result case Ok<VerifiedDevice>(:final VerifiedDevice value)) {
      setLink(value.hardwareId, DeviceLinkState.connected);
    }
    return result;
  }

  /// Every `(hardwareId, type)` pair [connect] was asked for, in order.
  final List<({String hardwareId, ApiDeviceType type})> connectRequests =
      <({String hardwareId, ApiDeviceType type})>[];

  /// Overrides what [connect] returns, per hardware id. Anything absent
  /// succeeds and lands in [DeviceLinkState.connected].
  final Map<String, AppFailure> connectFailures = <String, AppFailure>{};

  /// Completed by the test to release an in-flight [connect], so a widget test
  /// can pump while the attempt is still running and assert on what a
  /// half-finished connection looks like.
  Completer<void>? connectGate;

  @override
  Future<Result<void>> connect(String hardwareId, ApiDeviceType type) async {
    connectRequests.add((hardwareId: hardwareId, type: type));
    setLink(hardwareId, DeviceLinkState.connecting);
    await connectGate?.future;

    final AppFailure? failure = connectFailures[hardwareId];
    if (failure != null) {
      _links.remove(hardwareId);
      _publish();
      return Err<void>(failure);
    }
    setLink(hardwareId, DeviceLinkState.connected);
    return const Ok<void>(null);
  }

  /// Fixes [gpsFixes] will emit, in order, before the stream ends.
  ///
  /// Ending the stream is how a test says the link dropped — the real service
  /// does exactly that rather than reconnecting.
  List<PositionFix> gpsFixes_ = <PositionFix>[];

  /// Set to make [gpsFixes] fail, standing in for a device that is not
  /// present.
  AppFailure? gpsFailure;

  final List<({String hardwareId, ApiDeviceType type})> gpsRequests =
      <({String hardwareId, ApiDeviceType type})>[];

  /// Set to drive each [gpsFixes] call by hand, for a link that drops and
  /// comes back. Takes over from [gpsFixes_].
  Stream<PositionFix> Function()? gpsOpen;

  @override
  Stream<PositionFix> gpsFixes(String hardwareId, ApiDeviceType type) async* {
    gpsRequests.add((hardwareId: hardwareId, type: type));
    final AppFailure? failure = gpsFailure;
    if (failure != null) throw failure;
    final Stream<PositionFix> Function()? open = gpsOpen;
    if (open != null) {
      yield* open();
      return;
    }
    for (final PositionFix fix in gpsFixes_) {
      yield fix;
    }
  }

  /// Drives [obdReadings]. Push a snapshot to deliver a reading; close it to
  /// drop the link.
  ///
  /// A controller rather than a fixed list because a real poller runs for the
  /// whole session — a stream that ended after its last scripted reading would
  /// make every test look like a dropped adapter.
  final StreamController<ObdSnapshot> obdController =
      StreamController<ObdSnapshot>.broadcast();

  /// Set to make [obdReadings] fail, standing in for an adapter that is not
  /// plugged in.
  AppFailure? obdFailure;

  /// Every `(hardwareId, channels)` pair [obdReadings] was asked for.
  final List<({String hardwareId, List<ObdChannel> channels})> obdRequests =
      <({String hardwareId, List<ObdChannel> channels})>[];

  @override
  List<ObdChannel> get standardObdChannels => const <ObdChannel>[
    ObdChannel(
      name: 'Engine RPM',
      unit: 'rpm',
      mode: 1,
      pidHex: '0C',
      byteCount: 2,
      scale: 0.25,
      isStandard: true,
    ),
    ObdChannel(
      name: 'Coolant Temp (C)',
      unit: 'C',
      mode: 1,
      pidHex: '05',
      offset: -40,
      minInterval: Duration(seconds: 5),
      isStandard: true,
    ),
  ];

  @override
  List<ObdChannelGroup> get vehicleObdChannels => const <ObdChannelGroup>[
    ObdChannelGroup(
      name: 'Toyota GR86 / Subaru BRZ',
      channels: <ObdChannel>[
        ObdChannel(
          name: 'Engine Oil Temperature',
          unit: 'C',
          mode: 0x21,
          pidHex: '01',
          offset: -40,
          header: '7E0',
          minInterval: Duration(seconds: 5),
          isStandard: true,
        ),
      ],
    ),
  ];

  @override
  Stream<ObdSnapshot> obdReadings(
    String hardwareId,
    List<ObdChannel> channels,
  ) {
    obdRequests.add((hardwareId: hardwareId, channels: channels));
    final AppFailure? failure = obdFailure;
    if (failure != null) return Stream<ObdSnapshot>.error(failure);
    return obdController.stream;
  }

  @override
  Future<void> disconnect(String hardwareId) async {
    disconnected.add(hardwareId);
    _links.remove(hardwareId);
    _publish();
  }

  @override
  Future<bool> forget(String hardwareId) async {
    forgotten.add(hardwareId);
    _links.remove(hardwareId);
    _deviceInformation.remove(hardwareId);
    _publish();
    return bondRemovalSupported;
  }

  @override
  Stream<Map<String, DeviceLinkState>> linkStates() async* {
    yield currentLinkStates;
    yield* _linkStates.stream;
  }

  @override
  Map<String, DeviceLinkState> get currentLinkStates =>
      Map<String, DeviceLinkState>.unmodifiable(_links);

  final StreamController<Map<String, bool>> _carAnswerStates =
      StreamController<Map<String, bool>>.broadcast();
  final Map<String, bool?> _cars = <String, bool?>{};

  /// Every adapter whose car was asked, in order.
  final List<String> checkedCars = <String>[];

  @override
  Stream<Map<String, bool>> carAnswers() async* {
    yield currentCarAnswers;
    yield* _carAnswerStates.stream;
  }

  /// A linked adapter has an answering car unless a test says otherwise.
  @override
  Map<String, bool> get currentCarAnswers => <String, bool>{
    for (final MapEntry<String, DeviceLinkState> link in _links.entries)
      if (link.value == DeviceLinkState.connected &&
          (!_cars.containsKey(link.key) || _cars[link.key] != null))
        link.key: _cars[link.key] ?? true,
  };

  @override
  Future<void> checkCar(String hardwareId) async => checkedCars.add(hardwareId);

  /// What the car behind [hardwareId] says; null is not asked yet.
  void setCarAnswers(String hardwareId, bool? answers) {
    _cars[hardwareId] = answers;
    _carAnswerStates.add(currentCarAnswers);
  }

  @override
  Stream<Map<String, DeviceBattery>> batteryLevels() async* {
    yield currentBatteryLevels;
    yield* _batteryStates.stream;
  }

  @override
  Map<String, DeviceBattery> get currentBatteryLevels =>
      Map<String, DeviceBattery>.unmodifiable(_batteries);

  @override
  Stream<Map<String, DeviceGpsSignal>> gpsSignals() async* {
    yield currentGpsSignals;
    yield* _gpsSignalStates.stream;
  }

  @override
  Map<String, DeviceGpsSignal> get currentGpsSignals =>
      Map<String, DeviceGpsSignal>.unmodifiable(_gpsSignals);

  @override
  Stream<Map<String, DeviceInformation>> deviceInformation() async* {
    yield currentDeviceInformation;
    yield* _deviceInformationStates.stream;
  }

  @override
  Map<String, DeviceInformation> get currentDeviceInformation =>
      Map<String, DeviceInformation>.unmodifiable(_deviceInformation);

  /// Reports what a device published about itself, as though the standby link
  /// had read the Device Information Service.
  void setDeviceInformation(String hardwareId, DeviceInformation info) {
    _deviceInformation[hardwareId] = info;
    if (_deviceInformationStates.isClosed) return;
    _deviceInformationStates.add(currentDeviceInformation);
  }

  /// Reports a GPS signal reading, as though the device had pushed a data
  /// packet.
  void setGpsSignal(String hardwareId, DeviceGpsSignal signal) {
    _gpsSignals[hardwareId] = signal;
    if (_gpsSignalStates.isClosed) return;
    _gpsSignalStates.add(currentGpsSignals);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _linkStates.close();
    await _batteryStates.close();
    await _carAnswerStates.close();
    await _gpsSignalStates.close();
    await _deviceInformationStates.close();
    if (!obdController.isClosed) await obdController.close();
  }

  /// Puts a device into a link state, as though it had connected.
  void setLink(String hardwareId, DeviceLinkState state) {
    _links[hardwareId] = state;
    _publish();
  }

  /// Reports a charge level, as though the device had pushed a data packet.
  void setBattery(String hardwareId, DeviceBattery battery) {
    _batteries[hardwareId] = battery;
    if (_batteryStates.isClosed) return;
    _batteryStates.add(currentBatteryLevels);
  }

  void _publish() {
    if (_linkStates.isClosed) return;
    _linkStates.add(currentLinkStates);
    _carAnswerStates.add(currentCarAnswers);
  }
}

/// A convenience failure for tests that only care that verification failed.
const Err<VerifiedDevice> verifyRefused = Err<VerifiedDevice>(
  BluetoothFailure(BluetoothFailureReason.connectionFailed),
);
