import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'playback_channel.dart';

/// The ways to look at a replay. A free drive has no [line].
enum PlaybackTab { drive, line, graphs }

/// Chosen in place of a channel to colour a lap by its pace through each
/// mini-sector.
const String playbackMapPace = 'pace';

/// How one session's replay is set up.
///
/// `graphs` are channel ids, top first, and null until the driver chooses.
/// `mapChannel` is the channel that colours the map, [playbackMapPace], or null
/// for where the car braked and accelerated.
typedef PlaybackChoices = ({
  PlaybackTab tab,
  List<String>? graphs,
  String? mapChannel,
});

/// What the driver changed about each session's replay, by session id.
///
/// Held in memory only. Every session opens the same way until it is changed,
/// and a change to one says nothing about the next, or about tomorrow.
///
/// Deliberately separate from `obd.channels`, which is the *recording* list.
/// A driver may log six channels and want to look at two, and conflating the
/// two would mean turning a trace off stopped it being captured.
class PlaybackChoicesController
    extends FamilyNotifier<PlaybackChoices, String> {
  @override
  PlaybackChoices build(String sessionId) => (
    tab: PlaybackTab.drive,
    graphs: null,
    mapChannel: PlaybackChannel.speedId,
  );

  void showTab(PlaybackTab tab) =>
      state = (tab: tab, graphs: state.graphs, mapChannel: state.mapChannel);

  /// Chooses what colours the map; see [PlaybackChoices].
  void setMapChannel(String? id) =>
      state = (tab: state.tab, graphs: state.graphs, mapChannel: id);

  /// Plots exactly [ids], top lane first; none of them is a fair answer.
  ///
  /// Channels this lap cannot plot keep whatever room is left, so an edit
  /// here does not drop an engine channel another lap has. Taking every graph
  /// down drops those too: left behind, they would bring speed straight back
  /// as their stand-in.
  void show(List<String> ids, List<PlaybackChannel> available) => _plot(
    ids.isEmpty
        ? const <String>[]
        : <String>[
            ...ids,
            for (final String id in state.graphs ?? const <String>[])
              if (!available.any((PlaybackChannel c) => c.id == id)) id,
          ].take(PlaybackChannel.maxSelected).toList(),
  );

  /// The graphs to draw out of [available], top first: the driver's, or until
  /// they choose, the first preset the recording can fill.
  List<PlaybackChannel> shown(List<PlaybackChannel> available) {
    final List<String>? graphs = state.graphs;
    if (graphs != null) return shownChannels(graphs, available);
    for (final PlaybackPreset preset in PlaybackPreset.all) {
      final List<PlaybackChannel> channels = preset.resolve(available);
      if (channels.isNotEmpty) return channels;
    }
    return shownChannels(PlaybackChannel.defaultSelection, available);
  }

  /// Restacks the graphs in [order], top first. Ids the current lap cannot
  /// plot keep their place at the end rather than being forgotten, so
  /// reordering on one lap does not drop an engine channel another lap has.
  void reorder(List<String> order) => _plot(<String>[
    ...order,
    for (final String id in state.graphs ?? const <String>[])
      if (!order.contains(id)) id,
  ]);

  /// Plots a preset's channels, or clears them when they are already up.
  ///
  /// A replacement, not a merge: a preset is a whole question — "how is it
  /// handling", "where is the power" — and adding its traces to whatever was
  /// already up would answer neither.
  void togglePreset(PlaybackPreset preset, List<PlaybackChannel> available) =>
      _plot(<String>[
        if (!matches(preset, available))
          for (final PlaybackChannel channel in preset.resolve(available))
            channel.id,
      ]);

  /// Whether [preset] is exactly what is plotted now, in any order.
  bool matches(PlaybackPreset preset, List<PlaybackChannel> available) {
    final List<PlaybackChannel> channels = preset.resolve(available);
    return channels.isNotEmpty &&
        setEquals(
          <String>{for (final PlaybackChannel c in channels) c.id},
          <String>{for (final PlaybackChannel c in shown(available)) c.id},
        );
  }

  void _plot(List<String> ids) =>
      state = (tab: state.tab, graphs: ids, mapChannel: state.mapChannel);
}

final NotifierProviderFamily<PlaybackChoicesController, PlaybackChoices, String>
playbackChoicesProvider =
    NotifierProvider.family<PlaybackChoicesController, PlaybackChoices, String>(
      PlaybackChoicesController.new,
      name: 'playbackChoices',
    );
