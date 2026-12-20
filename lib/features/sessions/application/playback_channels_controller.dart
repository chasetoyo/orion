import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import 'playback_channel.dart';

/// Which channels the graph plots, as a JSON array of channel ids.
const String playbackChannelsKey = 'playback.channels';

/// Which single channel paints the map line, or absent for the mini-sector
/// delta colours.
const String playbackMapChannelKey = 'playback.mapChannel';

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

/// The channel painting the map line, or null for the delta colours.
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

  bool isSelected(PlaybackChannel channel) => state.contains(channel.id);

  /// Whether the plot is full. Adding a fourth trace is refused rather than
  /// dropping one silently: a driver who does not notice which trace vanished
  /// is reading a graph that no longer says what they think it does.
  bool get isFull => state.length >= PlaybackChannel.maxSelected;

  /// Adds or removes a channel. A new one goes to the bottom, so the graphs
  /// already up keep their places and the driver's order is never undone.
  ///
  /// Returns false when the plot was already full, so the caller can say so.
  Future<bool> toggle(
    PlaybackChannel channel,
    List<PlaybackChannel> available,
  ) async {
    final bool isOn = state.contains(channel.id);
    if (!isOn && isFull) return false;

    await _write(<String>[
      for (final String id in state)
        if (id != channel.id) id,
      if (!isOn) channel.id,
    ]);
    return true;
  }

  /// Restacks the graphs in [order], top first. Ids the current screen
  /// cannot plot keep their place at the end rather than being forgotten, so
  /// reordering on one lap does not drop an engine channel another lap has.
  Future<void> reorder(List<String> order) async {
    await _write(<String>[
      for (final String id in order)
        if (state.contains(id)) id,
      for (final String id in state)
        if (!order.contains(id)) id,
    ]);
  }

  /// Replaces the selection with a preset's channels.
  ///
  /// A replacement, not a merge: a preset is a whole question — "how is it
  /// handling", "where is the power" — and adding its traces to whatever was
  /// already up would answer neither.
  Future<void> applyPreset(
    PlaybackPreset preset,
    List<PlaybackChannel> available,
  ) async {
    await _write(<String>[
      for (final PlaybackChannel candidate in available)
        if (preset.channelIds.contains(candidate.id)) candidate.id,
    ]);
  }

  /// Whether [preset] is exactly what is plotted now.
  bool matches(PlaybackPreset preset) {
    if (state.length != preset.channelIds.length) return false;
    return state.every(preset.channelIds.contains);
  }

  /// Chooses which channel paints the map line; null restores the mini-sector
  /// delta colours.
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
    ref.invalidate(playbackChannelIdsProvider);
  }
}

final AutoDisposeNotifierProvider<PlaybackChannelsController, List<String>>
playbackChannelsControllerProvider =
    AutoDisposeNotifierProvider<PlaybackChannelsController, List<String>>(
      PlaybackChannelsController.new,
      name: 'playbackChannelsController',
    );
