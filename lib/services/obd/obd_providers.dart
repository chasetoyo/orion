import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/key_value_store.dart';
import '../../core/storage/storage_providers.dart';
import '../bluetooth/bluetooth_providers.dart';
import '../bluetooth/bluetooth_service.dart';
import 'obd_channel.dart';

/// Where the hardware id of the driver's OBD-II adapter is remembered.
///
/// Persisted for the same reason as the paired RaceBox: a session starts at a
/// track, and a track is where there is no signal. Asking the devices endpoint
/// which adapter is paired would silently record no engine data for anyone out
/// of coverage — which is everyone, at a circuit.
const String pairedObdAdapterKey = 'devices.obdAdapterHardwareId';

/// Where the chosen channel list is stored, as a JSON array.
const String obdChannelsKey = 'obd.channels';

/// Where channels the car refused are remembered, as a JSON array of names.
///
/// Written at the end of a session rather than held in memory, because that is
/// the only time anything actually asks the car — and the driver looks at the
/// editor afterwards, wondering why a column came out empty.
const String obdRetiredKey = 'obd.retiredChannels';

/// Records which channels the vehicle refused during the last session.
Future<void> rememberRetiredObdChannels(
  KeyValueStore store,
  List<String> names,
) async {
  if (names.isEmpty) {
    await store.remove(obdRetiredKey);
    return;
  }
  await store.setString(obdRetiredKey, jsonEncode(names));
}

/// Channels the vehicle refused, newest run wins.
List<String> readRetiredObdChannels(KeyValueStore store) {
  final String? stored = store.getString(obdRetiredKey);
  if (stored == null || stored.isEmpty) return const <String>[];
  try {
    final Object? parsed = jsonDecode(stored);
    if (parsed is! List<Object?>) return const <String>[];
    return <String>[
      for (final Object? entry in parsed)
        if (entry is String) entry,
    ];
  } catch (error) {
    debugPrint('Orion: could not read the retired OBD channels: $error');
    return const <String>[];
  }
}

/// Remembers, or forgets, which adapter the account has paired.
Future<void> rememberPairedObdAdapter(
  KeyValueStore store,
  String? hardwareId,
) async {
  if (hardwareId == null) {
    await store.remove(pairedObdAdapterKey);
    return;
  }
  await store.setString(pairedObdAdapterKey, hardwareId);
}

Future<void> saveObdChannels(
  KeyValueStore store,
  List<ObdChannel> channels,
) async {
  await store.setString(
    obdChannelsKey,
    jsonEncode(<Map<String, Object?>>[
      for (final ObdChannel channel in channels) channel.toJson(),
    ]),
  );
}

/// The adapter a session will poll, or null when there is none.
final Provider<String?> pairedObdAdapterProvider = Provider<String?>((Ref ref) {
  final String? id = ref
      .watch(keyValueStoreProvider)
      .getString(pairedObdAdapterKey);
  return id == null || id.isEmpty ? null : id;
}, name: 'pairedObdAdapter');

/// The channels a session will poll.
///
/// Defaults to the standard set rather than to nothing, so pairing an adapter
/// is enough to start logging — a driver should not have to visit a settings
/// screen before their first session records anything.
final Provider<List<ObdChannel>> obdChannelsProvider =
    Provider<List<ObdChannel>>((Ref ref) {
      final BluetoothService bluetooth = ref.watch(bluetoothServiceProvider);
      final List<ObdChannel> catalogue = bluetooth.standardObdChannels;
      final String? stored = ref
          .watch(keyValueStoreProvider)
          .getString(obdChannelsKey);
      if (stored == null) return defaultObdChannels(catalogue);

      final List<ObdChannel>? decoded = decodeObdChannels(stored);
      // A corrupt or half-written preference falls back to the defaults rather
      // than recording nothing. There is no honest way to guess what the driver
      // meant, and silence is the worst answer.
      if (decoded == null) return defaultObdChannels(catalogue);
      return refreshBuiltInChannels(decoded, <ObdChannel>[
        ...catalogue,
        for (final ObdChannelGroup group in bluetooth.vehicleObdChannels)
          ...group.channels,
      ]);
    }, name: 'obdChannels');

/// Takes built-in channels from [offered] rather than from storage.
///
/// The stored copy holds the request as it was when the driver switched the
/// channel on, so a corrected one would never reach them. A built-in channel
/// this build no longer offers is dropped: the editor has no row for it, so
/// nobody could switch it off.
List<ObdChannel> refreshBuiltInChannels(
  List<ObdChannel> stored,
  List<ObdChannel> offered,
) {
  final Map<String, ObdChannel> byName = <String, ObdChannel>{
    for (final ObdChannel channel in offered) channel.name: channel,
  };
  return <ObdChannel>[
    for (final ObdChannel channel in stored)
      if (!channel.isStandard) channel else ?byName[channel.name],
  ];
}

/// The catalogue minus vehicle speed, which GPS measures better than the
/// drivetrain reports it — and which RaceRender already has a column for.
List<ObdChannel> defaultObdChannels(List<ObdChannel> catalogue) => <ObdChannel>[
  for (final ObdChannel channel in catalogue)
    if (!channel.name.startsWith('Vehicle Speed')) channel,
];

/// The "of M" beside how many channels are on: the standard catalogue plus
/// whatever is selected from outside it, so M is never the smaller number.
int offeredObdChannelCount({
  required List<ObdChannel> selected,
  required List<ObdChannel> catalogue,
}) {
  final Set<String> standard = <String>{
    for (final ObdChannel channel in catalogue) channel.name,
  };
  return standard.length +
      selected.where((ObdChannel c) => !standard.contains(c.name)).length;
}

/// Parses a stored channel list, or null if it cannot be read at all.
List<ObdChannel>? decodeObdChannels(String stored) {
  try {
    final Object? parsed = jsonDecode(stored);
    if (parsed is! List<Object?>) return null;
    return <ObdChannel>[
      for (final Object? entry in parsed)
        if (entry is Map<String, Object?>) ObdChannel.fromJson(entry),
    ];
  } catch (error) {
    debugPrint('Orion: could not read the stored OBD channels: $error');
    return null;
  }
}
