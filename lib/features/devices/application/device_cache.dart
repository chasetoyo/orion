import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_device.dart';
import 'pending_device_op.dart';

/// The paired-device list as this phone last understood it, together with
/// whatever it still owes the server.
///
/// Devices used to be the one server-owned list with no local copy, on the
/// reasoning that you could not pair or unpair without a round trip anyway.
/// That reasoning was wrong in both directions: pairing is a *radio*
/// operation, which works perfectly with no signal, and a driver who cannot
/// see which devices they own is worst off in exactly the place they have no
/// signal — a paddock.
///
/// **Reads are synchronous**, so the Devices screen opens on the list it had
/// rather than a spinner that resolves into an error. Same contract as
/// `ProfileCache`: nothing here is authoritative, and a miss or a shape this
/// build no longer understands is a fetch, never an error.
///
/// **The list and the queue share one key, and that is deliberate.** They have
/// to agree — a listed device with no queued pair is one the account holds,
/// and a queued unpair whose device is still listed is a phantom the lap timer
/// would happily try to record from. Two `setString` calls can be interrupted
/// between them by a force-stop or a low-memory kill; one cannot.
class DeviceCache {
  const DeviceCache(this._store);

  /// Sign-out wipes every key it isn't told to keep, so a second account on
  /// the same handset inherits neither the list nor the queue.
  static const String snapshotKey = 'devices.cache.v1';

  /// The two keys this replaced, read once and then written back as one.
  ///
  /// Only reachable on a handset that ran a build between the offline queue
  /// landing and this change. Delete both, and [_readLegacy], once no such
  /// build is installed anywhere — losing them costs a cached list, which is
  /// nothing, but also a queued pairing, which is a device the driver thinks
  /// they registered.
  static const String legacyDevicesKey = 'devices.cache.list';
  static const String legacyPendingKey = 'devices.cache.pending';

  final KeyValueStore _store;

  /// What to open on. Already projected — a queued pair is in the list and a
  /// queued unpair is out of it — so the screen renders this as-is.
  DeviceSnapshot read() {
    final String? raw = _store.getString(snapshotKey);
    if (raw == null || raw.isEmpty) return _readLegacy();

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return DeviceSnapshot.empty;
      return DeviceSnapshot(
        devices: _decodeList(decoded['devices'], ApiDevice.fromJson),
        pending: _decodeList(decoded['pending'], PendingDeviceOp.fromJson),
      );
    } catch (error) {
      // A stored shape this build cannot read. Not an error — there is a
      // network and a parser that will produce a fresh one.
      debugPrint('Orion: could not read the cached devices: $error');
      return DeviceSnapshot.empty;
    }
  }

  Future<void> write({
    required List<ApiDevice> devices,
    required List<PendingDeviceOp> pending,
  }) {
    return _store.setString(
      snapshotKey,
      jsonEncode(<String, Object?>{
        'devices': <Object?>[
          for (final ApiDevice device in devices) device.toJson(),
        ],
        'pending': <Object?>[
          for (final PendingDeviceOp op in pending) op.toJson(),
        ],
      }),
    );
  }

  DeviceSnapshot _readLegacy() {
    List<T> read<T>(String key, T Function(Map<String, Object?>) fromJson) {
      final String? raw = _store.getString(key);
      if (raw == null || raw.isEmpty) return <T>[];
      try {
        return _decodeList(jsonDecode(raw), fromJson);
      } catch (_) {
        return <T>[];
      }
    }

    return DeviceSnapshot(
      devices: read(legacyDevicesKey, ApiDevice.fromJson),
      pending: read(legacyPendingKey, PendingDeviceOp.fromJson),
    );
  }

  static List<T> _decodeList<T>(
    Object? decoded,
    T Function(Map<String, Object?>) fromJson,
  ) {
    if (decoded is! List<Object?>) return <T>[];
    return <T>[
      for (final Object? entry in decoded)
        if (entry is Map<String, Object?>) fromJson(entry),
    ];
  }
}

/// One consistent picture of what this phone holds and what it still owes.
@immutable
class DeviceSnapshot {
  const DeviceSnapshot({required this.devices, required this.pending});

  static const DeviceSnapshot empty = DeviceSnapshot(
    devices: <ApiDevice>[],
    pending: <PendingDeviceOp>[],
  );

  final List<ApiDevice> devices;
  final List<PendingDeviceOp> pending;

  bool get isEmpty => devices.isEmpty && pending.isEmpty;
}

final Provider<DeviceCache> deviceCacheProvider = Provider<DeviceCache>(
  (Ref ref) => DeviceCache(ref.watch(keyValueStoreProvider)),
  name: 'deviceCache',
);
