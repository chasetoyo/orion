import '../api/models/api_device.dart';

/// A device seen in a scan, before anything has been confirmed about it.
class DiscoveredDevice {
  const DiscoveredDevice({
    required this.platformId,
    required this.name,
    required this.rssi,
    required this.type,
  });

  /// The platform's handle, and the only thing that can be reconnected to.
  ///
  /// Not a stable identity: a MAC on Android, a Core Bluetooth UUID on iOS.
  /// It is deliberately not what gets recorded against the account — see
  /// [VerifiedDevice.hardwareId].
  final String platformId;

  /// The advertised name, or empty when the device advertises none.
  final String name;

  /// Signal strength in dBm; closer to zero is stronger. Used only to sort
  /// the picker, so the device in the driver's hand floats to the top.
  final int rssi;

  final ApiDeviceType type;

  /// What to show when the device advertises no name.
  String get displayName => name.isNotEmpty ? name : platformId;
}

/// A device that has answered, with the identifier the account will use.
class VerifiedDevice {
  const VerifiedDevice({
    required this.platformId,
    required this.hardwareId,
    required this.name,
    required this.type,
    required this.identitySource,
  });

  final String platformId;

  /// The identifier recorded against the account, unique across all accounts.
  ///
  /// Resolved by the ladder in [DeviceIdentitySource] rather than taken from
  /// [platformId], because [platformId] is not the same fact on both
  /// platforms and would let one physical device be claimed twice.
  final String hardwareId;

  final String name;
  final ApiDeviceType type;
  final DeviceIdentitySource identitySource;

  /// Whether [hardwareId] is a real MAC address, and so may be labelled one.
  bool get hasMacAddress =>
      identitySource == DeviceIdentitySource.platformMacAddress;
}

/// Which rung of the identity ladder produced a device's [hardwareId].
///
/// Recorded rather than inferred so the UI can label the value honestly —
/// calling a Core Bluetooth UUID a "MAC address" is how goldcrust ended up
/// showing one under that heading on iOS.
enum DeviceIdentitySource {
  /// The device published it: a serial in the advertised name, a GATT Device
  /// Information Service characteristic, or manufacturer data. Identical on
  /// both platforms, so this rung never double-claims a device.
  deviceReported,

  /// Android's `remoteId`, which really is the hardware MAC.
  platformMacAddress,

  /// iOS's Core Bluetooth UUID. Stable for this install, but not derived from
  /// the peripheral, so the same device paired from an Android phone resolves
  /// differently. The last resort, and only for hardware that publishes
  /// nothing of its own.
  platformOpaqueId,
}
