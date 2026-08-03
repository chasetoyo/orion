import '../../core/result/app_failure.dart';
import '../../core/units/position_fix.dart';
import '../bluetooth/bluetooth_service.dart';
import 'telemetry_source.dart';

/// A paired RaceBox, at 25 Hz with measured load.
///
/// Holds no BLE knowledge of its own — [BluetoothService.raceBoxFixes] does
/// the scanning, connecting and decoding, so Spring stays confined to
/// `services/bluetooth/spring/`.
class RaceBoxTelemetrySource implements TelemetrySource {
  const RaceBoxTelemetrySource({
    required BluetoothService bluetooth,
    required String hardwareId,
  }) : _bluetooth = bluetooth,
       _hardwareId = hardwareId;

  final BluetoothService _bluetooth;
  final String _hardwareId;

  @override
  TelemetrySourceKind get kind => TelemetrySourceKind.raceBox;

  /// Needs a usable radio, not location permission — the position comes from
  /// the logger's own receiver.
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
  Stream<PositionFix> watch() => _bluetooth.raceBoxFixes(_hardwareId);
}
