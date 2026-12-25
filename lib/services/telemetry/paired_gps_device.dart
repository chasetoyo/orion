import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/key_value_store.dart';
import '../../core/storage/storage_providers.dart';
import '../api/models/api_device.dart';

/// The one GPS device this account records from.
@immutable
class PairedGpsDevice {
  const PairedGpsDevice({
    required this.hardwareId,
    required this.type,
    this.name = '',
  });

  final String hardwareId;
  final ApiDeviceType type;

  /// The name it advertises, which carries the RaceBox model. Empty for one
  /// remembered by a build that only kept the id.
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PairedGpsDevice &&
          other.hardwareId == hardwareId &&
          other.type == type &&
          other.name == name;

  @override
  int get hashCode => Object.hash(hardwareId, type, name);
}

/// Where the paired GPS device is remembered, as a JSON object.
///
/// Persisted rather than read from the devices endpoint at session start,
/// because a session starts at a track and a track is exactly where there is
/// no signal. Asking the network which devices are paired would fall back to
/// the phone for a driver with a logger sitting on the dash.
const String pairedGpsDeviceKey = 'devices.gpsDevice';

/// Where builds that only knew the RaceBox kept its bare hardware id. Still
/// read, so updating the app at a track does not lose the pairing.
const String pairedRaceBoxKey = 'devices.raceBoxHardwareId';

/// Remembers, or forgets, which GPS device the account has paired.
///
/// Written whenever the devices list is loaded or changed, so the value
/// tracks the server without the recorder ever having to ask it.
Future<void> rememberPairedGpsDevice(
  KeyValueStore store,
  PairedGpsDevice? device,
) async {
  if (device == null) {
    await store.remove(pairedGpsDeviceKey);
  } else {
    await store.setString(
      pairedGpsDeviceKey,
      jsonEncode(<String, Object?>{
        'hardware_id': device.hardwareId,
        'device_type': device.type.code,
        'device_name': device.name,
      }),
    );
  }
  // Last, so a force-stop in between leaves the new value winning.
  await store.remove(pairedRaceBoxKey);
}

PairedGpsDevice? readPairedGpsDevice(KeyValueStore store) {
  final String? stored = store.getString(pairedGpsDeviceKey);
  if (stored != null) {
    try {
      if (jsonDecode(stored) case {
        'hardware_id': final String hardwareId,
        'device_type': final int code,
        'device_name': final String name,
      } when hardwareId.isNotEmpty) {
        return PairedGpsDevice(
          hardwareId: hardwareId,
          type: ApiDeviceType.fromCode(code),
          name: name,
        );
      }
    } on FormatException catch (error) {
      debugPrint('Orion: could not read the paired GPS device: $error');
    }
  }
  final String? raceBoxId = store.getString(pairedRaceBoxKey);
  return raceBoxId == null || raceBoxId.isEmpty
      ? null
      : PairedGpsDevice(hardwareId: raceBoxId, type: ApiDeviceType.raceBoxMini);
}

/// The GPS device a session can record from, or null when there is none.
///
/// A provider rather than a bare read, and the distinction is load-bearing:
/// [KeyValueStore] is mutated in place, so nothing that merely reads it ever
/// hears about a change. Pairing a device wrote the key and left every reader
/// showing nothing paired until the app was restarted. Invalidating this is
/// how a fresh pairing reaches the screen — see
/// `DevicesController._rememberDevices`.
final Provider<PairedGpsDevice?> pairedGpsDeviceProvider =
    Provider<PairedGpsDevice?>(
      (Ref ref) => readPairedGpsDevice(ref.watch(keyValueStoreProvider)),
      name: 'pairedGpsDevice',
    );
