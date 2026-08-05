import 'package:flutter/foundation.dart';

/// The device's own verdict on its GPS solution, as it last reported it.
///
/// Only a RaceBox has anything to say here, and the reading arrives inside
/// the same telemetry stream as [DeviceBattery] — so a device with no entry
/// has not answered yet, the same absence convention as charge.
///
/// Shaped like `GpsQuality` (`features/lap_timer/application/session_readiness.dart`)
/// deliberately, down to rounding the error radius to the nearest metre — the
/// two describe the same fact from the same device, and a driver reading
/// "±3 ft" here should see the same number the readiness tile showed.
@immutable
class DeviceGpsSignal {
  const DeviceGpsSignal({required this.satellites, this.accuracyM});

  /// Satellites used in the solution, as the receiver counts them. Reported
  /// even without a usable fix — a rising count is itself useful while a unit
  /// warms up.
  final int satellites;

  /// Horizontal error radius, to the nearest metre. Null when the receiver
  /// has no fix good enough to put a number on.
  final int? accuracyM;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceGpsSignal &&
          other.satellites == satellites &&
          other.accuracyM == accuracyM;

  @override
  int get hashCode => Object.hash(satellites, accuracyM);

  @override
  String toString() => 'DeviceGpsSignal($satellites sats, ±${accuracyM}m)';
}
