import 'dart:async';
import 'dart:typed_data';

import 'package:racebox_ble/racebox_ble.dart';

import '../../test/support/fake_ble_backend.dart';
import 'test_circuit.dart';

/// A RaceBox and an OBD-II adapter in range of the phone, for the real
/// `SpringBluetoothService` to find, pair with and decode.
///
/// Only the radio is replaced. The RaceBox sends the packets a real one does,
/// byte for byte, and the adapter answers as text.
class ReplayedRadio extends FakeBleBackend {
  ReplayedRadio(this._clock)
    : super(
        devices: <BleDevice>[
          const BleDevice(id: raceBoxId, name: raceBoxName, rssi: -48),
          const BleDevice(id: adapterId, name: adapterName, rssi: -52),
        ],
      );

  static const String raceBoxId = 'E2:E0:00:00:00:01';
  static const String raceBoxName = 'RaceBox Mini S 1234567890';
  static const String adapterId = 'E2:E0:00:00:00:02';
  static const String adapterName = 'OBDII';

  final DriveClock _clock;

  /// Whether the RaceBox has power.
  bool _raceBoxOn = true;

  /// The RaceBox loses power: its link drops and nothing finds it again until
  /// [raceBoxOn].
  void raceBoxOff() {
    _raceBoxOn = false;
    connections[raceBoxId]?.drop();
  }

  void raceBoxOn() => _raceBoxOn = true;

  @override
  Stream<BleDevice> scan({
    DeviceProfile? profile,
    Duration timeout = const Duration(seconds: 10),
  }) => super
      .scan(profile: profile, timeout: timeout)
      .where((BleDevice device) => _raceBoxOn || device.id != raceBoxId);

  @override
  Future<BleConnection> connect(
    String deviceId,
    DeviceProfile profile, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (deviceId == raceBoxId && !_raceBoxOn) {
      throw BleConnectionException('$deviceId is not answering');
    }
    // A link that has gone is never handed out twice.
    if (connections[deviceId]?.currentState.isConnected != true) {
      connections[deviceId] = deviceId == raceBoxId
          ? _RaceBoxLink(_clock)
          : _AdapterLink(_clock);
    }
    return super.connect(deviceId, profile, timeout: timeout);
  }
}

class _RaceBoxLink extends FakeBleConnection {
  _RaceBoxLink(DriveClock clock) : super(deviceId: ReplayedRadio.raceBoxId) {
    Timer.periodic(const Duration(milliseconds: 40), (Timer timer) {
      if (!currentState.isConnected) {
        timer.cancel();
        return;
      }
      final Uint8List packet = _packet(clock.car, DateTime.now().toUtc());
      // Split the way a radio splits it: no notification carries a whole one.
      emit(packet.sublist(0, 60));
      emit(packet.sublist(60));
    });
  }

  static Uint8List _packet(CarState car, DateTime now) {
    final Uint8List payload = Uint8List(RaceBoxDataOffsets.payloadLength);
    ByteData.sublistView(payload)
      ..setUint16(RaceBoxDataOffsets.year, now.year, Endian.little)
      ..setUint8(RaceBoxDataOffsets.month, now.month)
      ..setUint8(RaceBoxDataOffsets.day, now.day)
      ..setUint8(RaceBoxDataOffsets.hour, now.hour)
      ..setUint8(RaceBoxDataOffsets.minute, now.minute)
      ..setUint8(RaceBoxDataOffsets.second, now.second)
      ..setUint8(
        RaceBoxDataOffsets.validityFlags,
        RaceBoxFlags.validDate |
            RaceBoxFlags.validTime |
            RaceBoxFlags.fullyResolved,
      )
      ..setInt32(
        RaceBoxDataOffsets.nanoseconds,
        (now.millisecond * 1000 + now.microsecond) * 1000,
        Endian.little,
      )
      ..setUint8(RaceBoxDataOffsets.fixStatus, 3)
      ..setUint8(RaceBoxDataOffsets.fixStatusFlags, RaceBoxFlags.fixOk)
      ..setUint8(RaceBoxDataOffsets.numberOfSvs, 18)
      ..setInt32(
        RaceBoxDataOffsets.longitude,
        (car.position.longitude * 1e7).round(),
        Endian.little,
      )
      ..setInt32(
        RaceBoxDataOffsets.latitude,
        (car.position.latitude * 1e7).round(),
        Endian.little,
      )
      ..setInt32(RaceBoxDataOffsets.mslAltitude, 200000, Endian.little)
      ..setUint32(RaceBoxDataOffsets.horizontalAccuracy, 500, Endian.little)
      ..setInt32(
        RaceBoxDataOffsets.speed,
        (car.speedMps * 1000).round(),
        Endian.little,
      )
      ..setInt32(
        RaceBoxDataOffsets.heading,
        (car.headingDegrees * 1e5).round(),
        Endian.little,
      )
      ..setUint8(RaceBoxDataOffsets.batteryStatus, 80)
      ..setInt16(
        RaceBoxDataOffsets.gForceX,
        (car.longitudinalG * 1000).round(),
        Endian.little,
      )
      ..setInt16(
        RaceBoxDataOffsets.gForceY,
        (car.lateralG * 1000).round(),
        Endian.little,
      )
      ..setInt16(RaceBoxDataOffsets.gForceZ, 1000, Endian.little);
    return UbxFramer.encode(
      messageClass: UbxFramer.raceBoxDataClass,
      messageId: UbxFramer.raceBoxDataId,
      payload: payload,
    );
  }
}

class _AdapterLink extends FakeBleConnection {
  _AdapterLink(this._clock) : super(deviceId: ReplayedRadio.adapterId) {
    answersAsElm327 = true;
  }

  /// About what a real adapter takes to answer.
  static const Duration _delay = Duration(milliseconds: 40);

  final DriveClock _clock;

  /// Engine speed, road speed and throttle. The car has no other sensors.
  @override
  Map<String, String> get elm327Replies {
    final CarState car = _clock.car;
    return <String, String>{
      '010C': '41 0C ${_hex((900 + car.speedMps * 200).round() * 4, 4)}',
      '010D': '41 0D ${_hex((car.speedMps * 3.6).round(), 2)}',
      '0111': '41 11 ${_hex(car.longitudinalG > 0 ? 200 : 20, 2)}',
    };
  }

  @override
  Future<void> write(List<int> bytes) async {
    await Future<void>.delayed(_delay);
    if (currentState.isConnected) await super.write(bytes);
  }

  static String _hex(int value, int digits) =>
      value.toRadixString(16).padLeft(digits, '0').toUpperCase();
}
