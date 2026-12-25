import '../../core/result/app_failure.dart';
import '../../core/units/position_fix.dart';
import '../bluetooth/bluetooth_service.dart';
import 'paired_gps_device.dart';
import 'telemetry_source.dart';

/// The paired GPS device. A RaceBox sends 25 Hz with measured load; a Dragy
/// about 10 Hz and position only.
///
/// Holds no BLE knowledge of its own — [BluetoothService.gpsFixes] does
/// the scanning, connecting and decoding, so Spring stays confined to
/// `services/bluetooth/spring/`.
class GpsDeviceTelemetrySource implements TelemetrySource {
  const GpsDeviceTelemetrySource({
    required BluetoothService bluetooth,
    required PairedGpsDevice device,
  }) : _bluetooth = bluetooth,
       _device = device;

  final BluetoothService _bluetooth;
  final PairedGpsDevice _device;

  @override
  TelemetrySourceKind get kind => TelemetrySourceKind.gpsDevice;

  /// Needs a usable radio, not location permission — the position comes from
  /// the device's own receiver.
  @override
  Future<AppFailure?> checkReady() async {
    final BluetoothAvailability availability = await _bluetooth.availability();
    return switch (availability) {
      BluetoothAvailability.ready => null,
      BluetoothAvailability.adapterOff => const BluetoothFailure(
        BluetoothFailureReason.adapterOff,
      ),
      BluetoothAvailability.unsupported => const BluetoothFailure(
        BluetoothFailureReason.unsupported,
      ),
      _ => const BluetoothFailure(BluetoothFailureReason.permissionDenied),
    };
  }

  @override
  Stream<PositionFix> watch() =>
      _bluetooth.gpsFixes(_device.hardwareId, _device.type);
}
