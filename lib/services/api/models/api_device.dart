import 'json.dart';

/// A model of hardware the app can pair with.
///
/// The integer codes are assigned by Perseus and enforced there by a CHECK
/// constraint, so they are a contract rather than a client convention — never
/// renumber them.
enum ApiDeviceType {
  /// A device type this build does not know about.
  ///
  /// Perseus can grow a code before the app ships support for it, and a store
  /// review cycle means some users will be on an older build when it does.
  /// Mapping the unknown to a case rather than throwing keeps that device
  /// listed and deletable instead of breaking the whole list.
  unknown(0),

  /// Every RaceBox model, not only the Mini it was named after.
  raceBoxMini(1),

  /// Any ELM327 OBD-II adapter, not only the brand it was named after.
  veepeak(2),
  dragy(3);

  const ApiDeviceType(this.code);

  final int code;

  static ApiDeviceType fromCode(int code) {
    for (final ApiDeviceType type in ApiDeviceType.values) {
      if (type.code == code) return type;
    }
    return ApiDeviceType.unknown;
  }

  /// Whether it is a position source. An account pairs one of these at a time.
  bool get isGps =>
      this == ApiDeviceType.raceBoxMini || this == ApiDeviceType.dragy;

  /// Whether this build can actually talk to the device.
  bool get isSupported => this != ApiDeviceType.unknown;
}

/// A device paired to the signed-in account.
class ApiDevice {
  const ApiDevice({
    required this.id,
    required this.deviceType,
    required this.deviceName,
    required this.hardwareId,
    this.createdAt,
    this.updatedAt,
  });

  factory ApiDevice.fromJson(Map<String, Object?> json) {
    return ApiDevice(
      id: json.string('id'),
      deviceType: ApiDeviceType.fromCode(json.integer('device_type')),
      deviceName: json.string('device_name'),
      hardwareId: json.string('mac_address'),
      createdAt: json.dateTimeOrNull('created_at'),
      updatedAt: json.dateTimeOrNull('updated_at'),
    );
  }

  final String id;
  final ApiDeviceType deviceType;
  final String deviceName;

  /// The stable identifier for the physical device, unique across all
  /// accounts.
  ///
  /// Named for what it is rather than for the column it lands in. It carries a
  /// real MAC where one is obtainable, but iOS does not expose a peripheral's
  /// MAC, so it may instead hold a serial the device published or a
  /// CoreBluetooth UUID. [isMacAddress] is what decides how to label it.
  final String hardwareId;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Whether [hardwareId] is a real MAC address rather than an opaque handle.
  ///
  /// Six colon-separated octets is the canonical form Perseus normalizes a MAC
  /// to, so anything else came from a different rung of the resolution ladder
  /// and must not be labelled "MAC address" to the user.
  bool get isMacAddress => _macPattern.hasMatch(hardwareId);

  static final RegExp _macPattern = RegExp(r'^([0-9A-F]{2}:){5}[0-9A-F]{2}$');

  /// The wire shape, as the server would have sent it.
  ///
  /// Round-trips through [ApiDevice.fromJson] so the paired list survives a
  /// launch with no signal — see `DeviceCache`. Writes go through
  /// [CreateDeviceRequest], which is a narrower shape on purpose.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'device_type': deviceType.code,
    'device_name': deviceName,
    'mac_address': hardwareId,
    'created_at': createdAt?.toUtc().toIso8601String(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiDevice &&
          other.id == id &&
          other.deviceType == deviceType &&
          other.deviceName == deviceName &&
          other.hardwareId == hardwareId;

  @override
  int get hashCode => Object.hash(id, deviceType, deviceName, hardwareId);
}

/// The payload for pairing a device.
class CreateDeviceRequest {
  const CreateDeviceRequest({
    required this.deviceType,
    required this.deviceName,
    required this.hardwareId,
  });

  final ApiDeviceType deviceType;
  final String deviceName;
  final String hardwareId;

  Map<String, Object?> toJson() => <String, Object?>{
    'device_type': deviceType.code,
    'device_name': deviceName,
    'mac_address': hardwareId,
  };
}
