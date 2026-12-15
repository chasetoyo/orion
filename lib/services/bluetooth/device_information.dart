import 'package:flutter/foundation.dart';

/// What a device says about itself: model, serial, revisions, maker.
///
/// Unlike `DeviceBattery` and `DeviceGpsSignal`, none of this is a reading. It
/// is read once off the standby link and stays true until the hardware is
/// replaced — so it is deliberately *not* cleared on disconnect. A RaceBox that
/// went flat still has the firmware it had five minutes ago, and blanking the
/// row would hide exactly what a driver is looking up when they come here to
/// check whether an update is due.
///
/// Every field is optional in the GATT specification and genuinely absent in
/// practice, so absence means "this device does not publish it" rather than
/// "we have not asked yet" — [isEmpty] is the test for the latter.
@immutable
class DeviceInformation {
  const DeviceInformation({
    this.modelNumber,
    this.serialNumber,
    this.firmwareRevision,
    this.hardwareRevision,
    this.manufacturer,
  });

  final String? modelNumber;
  final String? serialNumber;
  final String? firmwareRevision;
  final String? hardwareRevision;
  final String? manufacturer;

  /// Whether the device published nothing at all.
  bool get isEmpty =>
      modelNumber == null &&
      serialNumber == null &&
      firmwareRevision == null &&
      hardwareRevision == null &&
      manufacturer == null;

  bool get isNotEmpty => !isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceInformation &&
          other.modelNumber == modelNumber &&
          other.serialNumber == serialNumber &&
          other.firmwareRevision == firmwareRevision &&
          other.hardwareRevision == hardwareRevision &&
          other.manufacturer == manufacturer;

  @override
  int get hashCode => Object.hash(
    modelNumber,
    serialNumber,
    firmwareRevision,
    hardwareRevision,
    manufacturer,
  );

  @override
  String toString() =>
      'DeviceInformation(model: $modelNumber, serial: $serialNumber, '
      'firmware: $firmwareRevision, hardware: $hardwareRevision, '
      'manufacturer: $manufacturer)';
}
