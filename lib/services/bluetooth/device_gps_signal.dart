import 'package:flutter/foundation.dart';

/// The device's own verdict on its GPS solution, as it last reported it.
///
/// Only a RaceBox has anything to say here, and the reading arrives inside
/// the same telemetry stream as [DeviceBattery] — so a device with no entry
/// has not answered yet, the same absence convention as charge.
@immutable
class DeviceGpsSignal {
  const DeviceGpsSignal({required this.satellites, required this.fix});

  /// Satellites used in the solution, as the receiver counts them.
  final int satellites;

  final GpsFixQuality fix;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceGpsSignal &&
          other.satellites == satellites &&
          other.fix == fix;

  @override
  int get hashCode => Object.hash(satellites, fix);

  @override
  String toString() => 'DeviceGpsSignal($satellites sats, $fix)';
}

/// The device's location-solution verdict, in this app's own terms.
///
/// Mirrors `racebox_ble`'s `RaceBoxFixStatus` one for one, but declared here
/// rather than imported: Spring's packages are importable only under
/// `services/bluetooth/spring/`, and this is the type everything above that
/// boundary is allowed to know about.
enum GpsFixQuality { none, twoD, threeD, unknown }
