import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';

@immutable
class ObdChannelsState {
  const ObdChannelsState({
    this.selected = const <ObdChannel>[],
    this.catalogue = const <ObdChannel>[],
    this.vehicleGroups = const <ObdChannelGroup>[],
    this.custom = const <ObdChannel>[],
    this.retired = const <String>[],
    this.failure,
  });

  /// What the next session will poll, in the order it will poll them.
  final List<ObdChannel> selected;

  /// Every standard channel this build knows how to decode.
  final List<ObdChannel> catalogue;

  /// Manufacturer-specific channels, one group per car platform. Off until the
  /// driver switches one on.
  final List<ObdChannelGroup> vehicleGroups;

  /// Every channel the driver entered by hand, on or off.
  final List<ObdChannel> custom;

  /// Channels the car refused during the last session, by name.
  ///
  /// Kept so an empty column in an exported file has an explanation somewhere
  /// the driver can find it, rather than only in a log they will never read.
  final List<String> retired;

  final AppFailure? failure;

  bool isSelected(ObdChannel channel) =>
      selected.any((ObdChannel s) => s.name == channel.name);

  bool isRetired(ObdChannel channel) => retired.contains(channel.name);

  /// As [isSelected], for a hand-entered channel: a built-in one can carry the
  /// same name.
  bool isCustomSelected(ObdChannel channel) =>
      selected.any((ObdChannel s) => !s.isStandard && s.name == channel.name);

  ObdChannelsState copyWith({
    List<ObdChannel>? selected,
    List<ObdChannel>? catalogue,
    List<ObdChannelGroup>? vehicleGroups,
    List<ObdChannel>? custom,
    List<String>? retired,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return ObdChannelsState(
      selected: selected ?? this.selected,
      catalogue: catalogue ?? this.catalogue,
      vehicleGroups: vehicleGroups ?? this.vehicleGroups,
      custom: custom ?? this.custom,
      retired: retired ?? this.retired,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ObdChannelsState &&
          listEquals(other.selected, selected) &&
          listEquals(other.catalogue, catalogue) &&
          listEquals(other.vehicleGroups, vehicleGroups) &&
          listEquals(other.custom, custom) &&
          listEquals(other.retired, retired) &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(selected),
    Object.hashAll(catalogue),
    Object.hashAll(vehicleGroups),
    Object.hashAll(custom),
    Object.hashAll(retired),
    failure,
  );
}

/// Owns which engine channels a session polls.
///
/// Every change is written straight through to storage. There is no save
/// button and nothing to lose by leaving the screen: the list is the setting.
class ObdChannelsController extends AutoDisposeNotifier<ObdChannelsState> {
  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  ObdChannelsState build() {
    final List<ObdChannel> selected = ref.watch(obdChannelsProvider);
    return ObdChannelsState(
      selected: selected,
      custom: readCustomObdChannels(ref.watch(keyValueStoreProvider), selected),
      catalogue: ref.watch(bluetoothServiceProvider).standardObdChannels,
      vehicleGroups: ref.watch(bluetoothServiceProvider).vehicleObdChannels,
      retired: readRetiredObdChannels(ref.watch(keyValueStoreProvider)),
    );
  }

  /// Adds or removes a built-in channel, keeping the catalogue's own order so
  /// the list does not reshuffle itself under the driver's finger.
  Future<void> toggle(ObdChannel channel) async {
    final bool isOn = state.isSelected(channel);
    final List<ObdChannel> next = isOn
        ? <ObdChannel>[
            for (final ObdChannel existing in state.selected)
              if (existing.name != channel.name) existing,
          ]
        : _inCatalogueOrder(<ObdChannel>[...state.selected, channel]);

    await _write(next);
  }

  /// Switches a hand-entered channel on or off. Off keeps it: what took a
  /// driver minutes to type in is only thrown away by [removeCustom].
  Future<void> toggleCustom(ObdChannel channel) async {
    final bool isOn = state.isCustomSelected(channel);
    await _write(<ObdChannel>[
      // By name, so two channels never share a column.
      ..._without(state.selected, channel.name),
      if (!isOn) channel,
    ]);
  }

  /// Adds a hand-entered channel, or replaces one under [replacing]'s name.
  Future<bool> upsertCustom(ObdChannel channel, {String? replacing}) async {
    final bool clashes =
        channel.name != replacing &&
        <ObdChannel>[
          ...state.selected,
          ...state.custom,
        ].any((ObdChannel existing) => existing.name == channel.name);
    if (clashes) {
      // Reported through state as well as returned: the caller closes the
      // sheet either way, so a bare false was invisible to the driver.
      state = state.copyWith(failure: const DuplicateChannelNameFailure());
      return false;
    }

    final bool isNew = !state.custom.any((ObdChannel e) => e.name == replacing);
    List<ObdChannel> replacedIn(List<ObdChannel> channels) => <ObdChannel>[
      for (final ObdChannel existing in channels)
        if (!existing.isStandard && existing.name == replacing)
          channel
        else
          existing,
      if (isNew) channel,
    ];
    await _write(replacedIn(state.selected), custom: replacedIn(state.custom));
    return true;
  }

  Future<void> removeCustom(ObdChannel channel) => _write(<ObdChannel>[
    for (final ObdChannel existing in state.selected)
      if (existing.isStandard || existing.name != channel.name) existing,
  ], custom: _without(state.custom, channel.name));

  static List<ObdChannel> _without(List<ObdChannel> channels, String name) =>
      <ObdChannel>[
        for (final ObdChannel channel in channels)
          if (channel.name != name) channel,
      ];

  Future<void> _write(
    List<ObdChannel> channels, {
    List<ObdChannel>? custom,
  }) async {
    final List<ObdChannel> kept = custom ?? state.custom;
    // First, so an app that dies between the two has lost nothing.
    await saveCustomObdChannels(_prefs, kept);
    await saveObdChannels(_prefs, channels);
    state = state.copyWith(
      selected: channels,
      custom: kept,
      clearFailure: true,
    );
    // The store is mutated in place, so nothing tells the provider that reads
    // it to look again. Without this the recorder would keep polling whatever
    // the list was when it first asked.
    ref.invalidate(obdChannelsProvider);
  }

  /// Standard channels in catalogue order, then vehicle ones in theirs, then
  /// custom ones in the order they were added.
  List<ObdChannel> _inCatalogueOrder(List<ObdChannel> channels) {
    return <ObdChannel>[
      for (final ObdChannel known in <ObdChannel>[
        ...state.catalogue,
        for (final ObdChannelGroup group in state.vehicleGroups)
          ...group.channels,
      ])
        // A custom channel may already use a built-in name, and is kept below;
        // matching it here too would put the name in the list twice.
        if (channels.any(
          (ObdChannel c) => c.isStandard && c.name == known.name,
        ))
          known,
      for (final ObdChannel channel in channels)
        if (!channel.isStandard) channel,
    ];
  }
}

final AutoDisposeNotifierProvider<ObdChannelsController, ObdChannelsState>
obdChannelsControllerProvider =
    AutoDisposeNotifierProvider<ObdChannelsController, ObdChannelsState>(
      ObdChannelsController.new,
      name: 'obdChannelsController',
    );
