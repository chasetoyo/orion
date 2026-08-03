import '../../core/result/app_failure.dart';
import '../../core/units/position_fix.dart';
import '../location/location_service.dart';
import 'telemetry_source.dart';

/// The phone's own GNSS, and the fallback whenever no external logger is
/// available.
class PhoneTelemetrySource implements TelemetrySource {
  const PhoneTelemetrySource(this._location);

  final LocationService _location;

  @override
  TelemetrySourceKind get kind => TelemetrySourceKind.phone;

  @override
  Future<AppFailure?> checkReady() async {
    final LocationAvailability availability = await _location.availability();
    return availability.isGranted ? null : const PermissionFailure();
  }

  /// Fixes carry no [PositionFix.acceleration]: there is no IMU on this path,
  /// so the recorder differentiates position instead.
  @override
  Stream<PositionFix> watch() => _location.watch();
}
