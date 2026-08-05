import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:racebox_ble/racebox_ble.dart';

RaceBoxData _reading({
  required int satellites,
  RaceBoxFixStatus fixStatus = RaceBoxFixStatus.fix3d,
  bool fixOk = true,
  bool coordinatesInvalid = false,
  double horizontalAccuracyM = 0,
}) {
  return RaceBoxData(
    iTowMs: 0,
    timestampUtc: null,
    fixStatus: fixStatus,
    fixStatusFlags: fixOk ? RaceBoxFlags.fixOk : 0,
    validityFlags: 0,
    latLonFlags: coordinatesInvalid ? RaceBoxFlags.coordinatesInvalid : 0,
    satellites: satellites,
    latitude: 0,
    longitude: 0,
    wgsAltitudeM: 0,
    mslAltitudeM: 0,
    horizontalAccuracyM: horizontalAccuracyM,
    verticalAccuracyM: 0,
    speedMps: 0,
    headingDegrees: 0,
    speedAccuracyMps: 0,
    headingAccuracyDegrees: 0,
    pdop: 0,
    gForceX: 0,
    gForceY: 0,
    gForceZ: 0,
    rotationRateX: 0,
    rotationRateY: 0,
    rotationRateZ: 0,
    batteryByte: 0,
  );
}

void main() {
  group('SpringBluetoothService.toGpsSignal', () {
    test('carries satellite count straight through, fix or no fix', () {
      expect(
        SpringBluetoothService.toGpsSignal(_reading(satellites: 9)).satellites,
        9,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 4, fixStatus: RaceBoxFixStatus.none),
        ).satellites,
        4,
      );
    });

    test('reports accuracy, rounded to the metre, for a valid fix', () {
      final DeviceGpsSignal signal = SpringBluetoothService.toGpsSignal(
        _reading(satellites: 9, horizontalAccuracyM: 3.6),
      );
      expect(signal.accuracyM, 4);
    });

    test('omits accuracy when the receiver has no usable fix', () {
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 0, fixStatus: RaceBoxFixStatus.none),
        ).accuracyM,
        isNull,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 6, fixStatus: RaceBoxFixStatus.fix2d),
        ).accuracyM,
        isNull,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 8, fixOk: false),
        ).accuracyM,
        isNull,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 8, coordinatesInvalid: true),
        ).accuracyM,
        isNull,
      );
    });
  });
}
