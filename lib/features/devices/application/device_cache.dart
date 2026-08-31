import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_device.dart';
import 'pending_device_op.dart';

/// The paired-device list as this phone last understood it, plus whatever it
/// still owes the server.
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
class DeviceCache {
  const DeviceCache(this._store);

  /// Sign-out wipes every key it isn't told to keep, so a second account on
  /// the same handset inherits neither the list nor the queue.
  static const String devicesKey = 'devices.cache.list';
  static const String pendingKey = 'devices.cache.pending';

  final KeyValueStore _store;

  /// The devices to show. Already projected — a queued pair is in here and a
  /// queued unpair is not, so the screen renders this as-is.
  List<ApiDevice> readDevices() =>
      _readList(devicesKey, ApiDevice.fromJson) ?? const <ApiDevice>[];

  Future<void> writeDevices(List<ApiDevice> devices) {
    return _store.setString(
      devicesKey,
      jsonEncode(<Object?>[
        for (final ApiDevice device in devices) device.toJson(),
      ]),
    );
  }

  /// What Perseus has not been told yet, oldest first — the order it is
  /// replayed in.
  List<PendingDeviceOp> readPending() =>
      _readList(pendingKey, PendingDeviceOp.fromJson) ??
      const <PendingDeviceOp>[];

  Future<void> writePending(List<PendingDeviceOp> pending) {
    return _store.setString(
      pendingKey,
      jsonEncode(<Object?>[
        for (final PendingDeviceOp op in pending) op.toJson(),
      ]),
    );
  }

  List<T>? _readList<T>(String key, T Function(Map<String, Object?>) fromJson) {
    final String? raw = _store.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) return null;
      return <T>[
        for (final Object? entry in decoded)
          if (entry is Map<String, Object?>) fromJson(entry),
      ];
    } catch (_) {
      // A stored shape this build cannot read. Not an error — there is a
      // network and a parser that will produce a fresh one.
      return null;
    }
  }
}

final Provider<DeviceCache> deviceCacheProvider = Provider<DeviceCache>(
  (Ref ref) => DeviceCache(ref.watch(keyValueStoreProvider)),
  name: 'deviceCache',
);
