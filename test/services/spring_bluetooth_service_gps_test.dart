import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/bluetooth/device_gps_signal.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:racebox_ble/racebox_ble.dart';

RaceBoxData _reading({
  required int satellites,
  required RaceBoxFixStatus fixStatus,
}) {
  return RaceBoxData(
    iTowMs: 0,
    timestampUtc: null,
    fixStatus: fixStatus,
    fixStatusFlags: 0,
    validityFlags: 0,
    latLonFlags: 0,
    satellites: satellites,
    latitude: 0,
    longitude: 0,
    wgsAltitudeM: 0,
    mslAltitudeM: 0,
    horizontalAccuracyM: 0,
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
    test('carries satellite count straight through', () {
      final DeviceGpsSignal signal = SpringBluetoothService.toGpsSignal(
        _reading(satellites: 9, fixStatus: RaceBoxFixStatus.fix3d),
      );
      expect(signal.satellites, 9);
    });

    test("maps every fix status onto this app's own enum", () {
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 0, fixStatus: RaceBoxFixStatus.none),
        ).fix,
        GpsFixQuality.none,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 4, fixStatus: RaceBoxFixStatus.fix2d),
        ).fix,
        GpsFixQuality.twoD,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 9, fixStatus: RaceBoxFixStatus.fix3d),
        ).fix,
        GpsFixQuality.threeD,
      );
      expect(
        SpringBluetoothService.toGpsSignal(
          _reading(satellites: 0, fixStatus: RaceBoxFixStatus.unknown),
        ).fix,
        GpsFixQuality.unknown,
      );
    });
  });
}
