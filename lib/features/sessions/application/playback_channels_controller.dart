import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import 'playback_channel.dart';

/// Which channels the graph plots, as a JSON array of channel ids.
const String playbackChannelsKey = 'playback.channels';

/// The driver's own pick of graphs, kept while a preset is up.
const String playbackCustomKey = 'playback.customChannels';

/// Which single channel paints the map line, or absent for the default: where
/// a lap braked and accelerated.
const String playbackMapChannelKey = 'playback.mapChannel';

/// Stored in place of a channel to colour a lap by its pace through each
/// mini-sector.
const String playbackMapPace = 'pace';

/// The driver's chosen traces.
///
/// Deliberately separate from `obd.channels`, which is the *recording* list.
/// A driver may log six channels and want to look at two, and conflating the
/// two would mean turning a trace off stopped it being captured.
final Provider<List<String>> playbackChannelIdsProvider =
    Provider<List<String>>((Ref ref) {
      final String? stored = ref
          .watch(keyValueStoreProvider)
          .getString(playbackChannelsKey);
      if (stored == null) return PlaybackChannel.defaultSelection;
      return decodePlaybackChannelIds(stored) ??
          PlaybackChannel.defaultSelection;
    }, name: 'playbackChannelIds');

/// Whether the driver has ever chosen graphs. Until then a lap opens on its
/// first preset.
final Provider<bool> playbackGraphsChosenProvider = Provider<bool>(
  (Ref ref) =>
      ref.watch(keyValueStoreProvider).getString(playbackChannelsKey) != null,
  name: 'playbackGraphsChosen',
);

/// The channel painting the map line, [playbackMapPace], or null for the
/// default.
final Provider<String?> playbackMapChannelProvider = Provider<String?>((
  Ref ref,
) {
  final String? id = ref
      .watch(keyValueStoreProvider)
      .getString(playbackMapChannelKey);
  return id == null || id.isEmpty ? null : id;
}, name: 'playbackMapChannel');

/// Parses a stored id list, or null when it cannot be read at all.
List<String>? decodePlaybackChannelIds(String stored) {
  try {
    final Object? parsed = jsonDecode(stored);
    if (parsed is! List<Object?>) return null;
    return <String>[
      for (final Object? entry in parsed)
        if (entry is String) entry,
    ];
  } catch (error) {
    debugPrint('Orion: could not read the stored playback channels: $error');
    return null;
  }
}

/// Owns the playback selection, writing straight through to storage.
///
/// No save button: the list is the setting, so leaving the screen mid-change
/// can never lose one.
class PlaybackChannelsController extends AutoDisposeNotifier<List<String>> {
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  List<String> build() => ref.watch(playbackChannelIdsProvider);

  /// Plots exactly [ids], top lane first; none of them is a fair answer.
  ///
  /// Channels this lap cannot plot keep whatever room is left, so an edit
  /// here does not drop an engine channel another lap has. Taking every graph
  /// down drops those too: left behind, they would bring speed straight back
  /// as their stand-in.
  Future<void> show(List<String> ids, List<PlaybackChannel> available) {
    return _write(
      ids.isEmpty
          ? const <String>[]
          : <String>[
              ...ids,
              for (final String id in state)
                if (!available.any((PlaybackChannel c) => c.id == id)) id,
            ].take(PlaybackChannel.maxSelected).toList(),
    );
  }

  /// The driver's own pick, or none if they never made one.
  List<String> get custom => switch (_prefs.getString(playbackCustomKey)) {
    null => const <String>[],
    final String stored => decodePlaybackChannelIds(stored) ?? const <String>[],
  };

  /// Plots the driver's own pick, and keeps it for the next time they leave a
  /// preset.
  Future<void> showCustom(
    List<String> ids,
    List<PlaybackChannel> available,
  ) async {
    await _prefs.setString(playbackCustomKey, jsonEncode(ids));
    await show(ids, available);
  }

  /// Restacks the graphs in [order], top first. Ids the current screen
  /// cannot plot keep their place at the end rather than being forgotten, so
  /// reordering on one lap does not drop an engine channel another lap has.
  Future<void> reorder(List<String> order) async {
    await _write(<String>[
      ...order,
      for (final String id in state)
        if (!order.contains(id)) id,
    ]);
  }

  /// Plots a preset's channels, or clears them when they are already up.
  ///
  /// A replacement, not a merge: a preset is a whole question — "how is it
  /// handling", "where is the power" — and adding its traces to whatever was
  /// already up would answer neither.
  Future<void> togglePreset(
    PlaybackPreset preset,
    List<PlaybackChannel> available,
  ) async {
    if (matches(preset, available)) return _write(const <String>[]);
    await _write(<String>[
      for (final PlaybackChannel channel in preset.resolve(available))
        channel.id,
    ]);
  }

  /// Whether [preset] is exactly what is plotted now, in any order.
  bool matches(PlaybackPreset preset, List<PlaybackChannel> available) {
    final List<PlaybackChannel> channels = preset.resolve(available);
    return channels.isNotEmpty &&
        setEquals(
          <String>{for (final PlaybackChannel c in channels) c.id},
          <String>{
            for (final PlaybackChannel c in shownChannels(state, available))
              c.id,
          },
        );
  }

  /// Chooses which channel paints the map line; null restores the
  /// default.
  Future<void> setMapChannel(String? id) async {
    if (id == null) {
      await _prefs.remove(playbackMapChannelKey);
    } else {
      await _prefs.setString(playbackMapChannelKey, id);
    }
    ref.invalidate(playbackMapChannelProvider);
  }

  Future<void> _write(List<String> ids) async {
    await _prefs.setString(playbackChannelsKey, jsonEncode(ids));
    state = ids;
    // The store mutates in place, so nothing tells the provider that reads it
    // to look again — the same trap already fixed twice in the OBD work.
    ref
      ..invalidate(playbackChannelIdsProvider)
      ..invalidate(playbackGraphsChosenProvider);
  }
}

final AutoDisposeNotifierProvider<PlaybackChannelsController, List<String>>
playbackChannelsControllerProvider =
    AutoDisposeNotifierProvider<PlaybackChannelsController, List<String>>(
      PlaybackChannelsController.new,
      name: 'playbackChannelsController',
    );
