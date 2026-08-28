import 'package:flutter/foundation.dart';

/// How much charge a device has left, as it last reported it.
///
/// Only devices that volunteer this have one — a RaceBox puts its battery byte
/// in every data packet, and an ELM327 adapter is powered by the car and has
/// nothing to report. Absence therefore means "this device does not say",
/// never "empty", so the UI omits the readout rather than showing a zero.
@immutable
class DeviceBattery {
  const DeviceBattery({required this.percent, required this.isCharging});

  /// 0–100, as the device reported it.
  final int percent;

  final bool isCharging;

  /// Where the readout stops being reassurance and starts being a warning.
  ///
  /// A track day is hours long and a Mini runs about twenty on a full charge,
  /// so this is deliberately generous: the useful moment to tell a driver to
  /// find a cable is in the paddock, not once the pit lane is open.
  static const int lowThreshold = 30;

  /// Where a warning becomes a deadline. Below this a Mini has under an hour
  /// left, which is less than a session plus the queue for it.
  static const int criticalThreshold = 10;

  bool get isLow => !isCharging && percent <= lowThreshold;

  bool get isCritical => !isCharging && percent <= criticalThreshold;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceBattery &&
          other.percent == percent &&
          other.isCharging == isCharging;

  @override
  int get hashCode => Object.hash(percent, isCharging);

  @override
  String toString() => 'DeviceBattery($percent%, charging: $isCharging)';
}
