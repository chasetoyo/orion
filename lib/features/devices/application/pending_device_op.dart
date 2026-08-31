import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../services/api/models/api_device.dart';
import '../../../services/api/models/json.dart';

/// A pairing or unpairing that has happened on this phone but not yet at
/// Perseus.
///
/// Most tracks have no usable signal, which is precisely where a driver is
/// most likely to be holding a new RaceBox. Blocking the pairing on a round
/// trip meant the app's one indispensable job — recording a session — was
/// gated on a call that has nothing to do with recording.
///
/// What makes deferring it safe: **a session carries no device id.** Nothing
/// in a `BackfillRequest` references the row this op will create, and the lap
/// timer reads its hardware from the mirror in `KeyValueStore`, not from the
/// server's list. So a queued pair that Perseus later refuses costs a row in
/// a list, never a drive.
@immutable
class PendingDeviceOp {
  const PendingDeviceOp({
    required this.kind,
    required this.deviceId,
    required this.queuedAt,
    this.deviceType,
    this.deviceName,
    this.hardwareId,
  });

  factory PendingDeviceOp.pair({
    required ApiDevice device,
    required DateTime queuedAt,
  }) {
    return PendingDeviceOp(
      kind: PendingDeviceOpKind.pair,
      deviceId: device.id,
      deviceType: device.deviceType,
      deviceName: device.deviceName,
      hardwareId: device.hardwareId,
      queuedAt: queuedAt,
    );
  }

  factory PendingDeviceOp.unpair({
    required String deviceId,
    required DateTime queuedAt,
  }) {
    return PendingDeviceOp(
      kind: PendingDeviceOpKind.unpair,
      deviceId: deviceId,
      queuedAt: queuedAt,
    );
  }

  factory PendingDeviceOp.fromJson(Map<String, Object?> json) {
    return PendingDeviceOp(
      kind: json.string('kind') == 'unpair'
          ? PendingDeviceOpKind.unpair
          : PendingDeviceOpKind.pair,
      deviceId: json.string('device_id'),
      deviceType: json['device_type'] == null
          ? null
          : ApiDeviceType.fromCode(json.integer('device_type')),
      deviceName: json.stringOrNull('device_name'),
      hardwareId: json.stringOrNull('hardware_id'),
      queuedAt: json.dateTimeOrNull('queued_at') ?? DateTime.now(),
    );
  }

  final PendingDeviceOpKind kind;

  /// The device this op is about. For a queued pair that is a provisional id
  /// minted by [newLocalDeviceId]; for an unpair it is always a real server
  /// id, because a pair that never reached the server is cancelled outright
  /// rather than followed by a delete.
  final String deviceId;

  final ApiDeviceType? deviceType;
  final String? deviceName;
  final String? hardwareId;
  final DateTime queuedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': kind.name,
    'device_id': deviceId,
    'device_type': deviceType?.code,
    'device_name': deviceName,
    'hardware_id': hardwareId,
    'queued_at': queuedAt.toUtc().toIso8601String(),
  };

  /// The request this op replays, or null if it is not a pair.
  CreateDeviceRequest? get request {
    if (kind != PendingDeviceOpKind.pair) return null;
    final ApiDeviceType? type = deviceType;
    if (type == null || hardwareId == null) return null;
    return CreateDeviceRequest(
      deviceType: type,
      deviceName: deviceName ?? '',
      hardwareId: hardwareId!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingDeviceOp &&
          other.kind == kind &&
          other.deviceId == deviceId &&
          other.deviceType == deviceType &&
          other.deviceName == deviceName &&
          other.hardwareId == hardwareId &&
          other.queuedAt == queuedAt;

  @override
  int get hashCode =>
      Object.hash(kind, deviceId, deviceType, deviceName, hardwareId, queuedAt);
}

enum PendingDeviceOpKind { pair, unpair }

/// Marks an id this phone minted rather than one Perseus assigned.
///
/// A prefix and not a flag on [ApiDevice], because the id travels further than
/// the model does — into the battery map, the detail route's argument, the
/// removal path — and every one of those places is better off being able to
/// ask the id itself.
const String localDeviceIdPrefix = 'local-';

bool isLocalDeviceId(String id) => id.startsWith(localDeviceIdPrefix);

/// Unique enough without pulling in a UUID package — the same trick session
/// recordings use for their ids.
String newLocalDeviceId([DateTime? now]) {
  final DateTime moment = now ?? DateTime.now();
  final int suffix = math.Random().nextInt(0xFFFFFF);
  return '$localDeviceIdPrefix${moment.microsecondsSinceEpoch}-'
      '${suffix.toRadixString(16).padLeft(6, '0')}';
}
