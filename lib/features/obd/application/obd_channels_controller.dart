import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/obd/obd_snapshot.dart';

@immutable
class ObdChannelsState {
  const ObdChannelsState({
    this.selected = const <ObdChannel>[],
    this.catalogue = const <ObdChannel>[],
    this.vehicleGroups = const <ObdChannelGroup>[],
    this.retired = const <String>[],
    this.testing,
    this.reading,
    this.failure,
  });

  /// What the next session will poll, in the order it will poll them.
  final List<ObdChannel> selected;

  /// Every standard channel this build knows how to decode.
  final List<ObdChannel> catalogue;

  /// Manufacturer-specific channels, one group per car platform. Off until the
  /// driver switches one on.
  final List<ObdChannelGroup> vehicleGroups;

  /// Channels the car refused during the last session, by name.
  ///
  /// Kept so an empty column in an exported file has an explanation somewhere
  /// the driver can find it, rather than only in a log they will never read.
  final List<String> retired;

  /// The channel a one-shot read is running against, or null.
  final String? testing;

  /// The value the last test produced, if it produced one.
  final ({String name, double value})? reading;

  final AppFailure? failure;

  bool isSelected(ObdChannel channel) =>
      selected.any((ObdChannel s) => s.name == channel.name);

  bool isRetired(ObdChannel channel) => retired.contains(channel.name);

  /// Selected channels the driver entered by hand.
  List<ObdChannel> get custom => <ObdChannel>[
    for (final ObdChannel channel in selected)
      if (!channel.isStandard) channel,
  ];

  ObdChannelsState copyWith({
    List<ObdChannel>? selected,
    List<ObdChannel>? catalogue,
    List<ObdChannelGroup>? vehicleGroups,
    List<String>? retired,
    String? testing,
    ({String name, double value})? reading,
    AppFailure? failure,
    bool clearTesting = false,
    bool clearReading = false,
    bool clearFailure = false,
  }) {
    return ObdChannelsState(
      selected: selected ?? this.selected,
      catalogue: catalogue ?? this.catalogue,
      vehicleGroups: vehicleGroups ?? this.vehicleGroups,
      retired: retired ?? this.retired,
      testing: clearTesting ? null : (testing ?? this.testing),
      reading: clearReading ? null : (reading ?? this.reading),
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
          listEquals(other.retired, retired) &&
          other.testing == testing &&
          other.reading == reading &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(selected),
    Object.hashAll(catalogue),
    Object.hashAll(vehicleGroups),
    Object.hashAll(retired),
    testing,
    reading,
    failure,
  );
}

/// Owns which engine channels a session polls.
///
/// Every change is written straight through to storage. There is no save
/// button and nothing to lose by leaving the screen: the list is the setting.
class ObdChannelsController extends AutoDisposeNotifier<ObdChannelsState> {
  /// How long a one-shot test waits before giving up.
  ///
  /// Generous, because it covers a scan, a connect, the adapter's AT init and
  /// then the query itself — the whole thing a real session does, done once.
  static const Duration testTimeout = Duration(seconds: 25);

  BluetoothService get _bluetooth => ref.read(bluetoothServiceProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  ObdChannelsState build() {
    return ObdChannelsState(
      selected: ref.watch(obdChannelsProvider),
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

  /// Adds a hand-entered channel, or replaces one under [replacing]'s name.
  Future<bool> upsertCustom(ObdChannel channel, {String? replacing}) async {
    final bool clashes = state.selected.any(
      (ObdChannel existing) =>
          existing.name == channel.name && existing.name != replacing,
    );
    if (clashes) {
      // Reported through state as well as returned: the caller closes the
      // sheet either way, so a bare false was invisible to the driver.
      state = state.copyWith(failure: const DuplicateChannelNameFailure());
      return false;
    }

    final List<ObdChannel> next = <ObdChannel>[
      for (final ObdChannel existing in state.selected)
        if (existing.name == replacing) channel else existing,
      if (replacing == null ||
          !state.selected.any((ObdChannel e) => e.name == replacing))
        channel,
    ];
    await _write(next);
    return true;
  }

  Future<void> removeCustom(ObdChannel channel) async {
    await _write(<ObdChannel>[
      for (final ObdChannel existing in state.selected)
        if (existing.name != channel.name) existing,
    ]);
  }

  /// Reads [channel] once against the paired adapter.
  ///
  /// The whole point is to catch a mistyped PID in the paddock rather than in
  /// the file opened that evening. Implemented on top of the ordinary reading
  /// stream rather than a bespoke path, so a test that passes here is proof the
  /// real session will work: if the car does not implement the PID, the poller
  /// retires it and the stream ends without a value.
  Future<void> test(ObdChannel channel) async {
    final String? adapter = ref.read(pairedObdAdapterProvider);
    if (adapter == null) {
      state = state.copyWith(
        failure: const BluetoothFailure(BluetoothFailureReason.unsupported),
        clearReading: true,
      );
      return;
    }

    state = state.copyWith(
      testing: channel.name,
      clearReading: true,
      clearFailure: true,
    );

    try {
      final ObdSnapshot snapshot = await _bluetooth
          .obdReadings(adapter, <ObdChannel>[channel])
          .first
          .timeout(testTimeout);
      final double? value = snapshot.values[channel.name];
      // A test is the freshest fact about a channel, so it revises what the
      // last session concluded — a car that answers now is not refusing it,
      // whatever happened on track last weekend.
      if (value == null) {
        await _markRetired(channel.name, retired: true);
        state = state.copyWith(
          clearTesting: true,
          failure: const BluetoothFailure(BluetoothFailureReason.wrongDevice),
        );
      } else {
        await _markRetired(channel.name, retired: false);
        state = state.copyWith(
          clearTesting: true,
          reading: (name: channel.name, value: value),
        );
      }
    } catch (error) {
      debugPrint('Orion: OBD channel test failed: $error');
      // An AppFailure is the link itself failing, which says nothing about
      // this channel, so it is reported without being recorded against it.
      // Anything else is the StateError `first` throws on an empty stream,
      // which is the same fact as a refusal: the car did not answer.
      if (error is AppFailure) {
        state = state.copyWith(clearTesting: true, failure: error);
        return;
      }
      await _markRetired(channel.name, retired: true);
      state = state.copyWith(
        clearTesting: true,
        failure: const BluetoothFailure(BluetoothFailureReason.wrongDevice),
      );
    }
  }

  void clearFeedback() {
    if (state.reading == null && state.failure == null) return;
    state = state.copyWith(clearReading: true, clearFailure: true);
  }

  /// Adds or removes one name from the remembered refusals.
  Future<void> _markRetired(String name, {required bool retired}) async {
    final List<String> next = <String>[
      for (final String existing in state.retired)
        if (existing != name) existing,
      if (retired) name,
    ];
    if (listEquals(next, state.retired)) return;
    await rememberRetiredObdChannels(_prefs, next);
    state = state.copyWith(retired: next);
  }

  Future<void> _write(List<ObdChannel> channels) async {
    await saveObdChannels(_prefs, channels);
    state = state.copyWith(selected: channels, clearFailure: true);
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
