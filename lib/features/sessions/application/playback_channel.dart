import 'package:flutter/foundation.dart';

import '../../../core/units/measurements.dart';
import '../../../services/database/stored_session.dart';

/// One plottable trace through a lap.
///
/// Deliberately one type for two sources. A channel recorded by the phone and
/// one read off the engine are the same thing to a graph, a picker and a map
/// line, and giving them separate types would mean writing each of those three
/// twice.
@immutable
class PlaybackChannel {
  const PlaybackChannel({
    required this.id,
    required this.label,
    required this.unit,
    required this.isBuiltIn,
    this.decimals = 1,
  });

  /// An engine channel, keyed by its name as the adapter recorded it.
  const PlaybackChannel.engine(String name)
    : this(
        id: name,
        label: name,
        // The name already carries the unit for a standard channel, 'Coolant
        // Temp (C)', so repeating it in the readout would read as a stutter.
        unit: '',
        isBuiltIn: false,
        decimals: 0,
      );

  /// Stable across builds, because it is what the selection is persisted by.
  /// For an engine channel this is the channel's name, which is also its
  /// exported column header.
  final String id;

  final String label;
  final String unit;

  /// Whether this comes from the sample's own columns rather than its OBD map.
  /// Built-ins exist on every session ever recorded; engine channels only on
  /// sessions driven with an adapter.
  final bool isBuiltIn;

  /// How many decimal places the readout shows. RPM wants none, a G figure
  /// wants two.
  final int decimals;

  /// This channel's value on [sample], or null when the sample does not carry
  /// one — which for an engine channel is most samples, since readings are
  /// stored only where they changed.
  double? valueFor(StoredSample sample) {
    return switch (id) {
      speedId => sample.speedMph,
      longitudinalGId => sample.accelX,
      lateralGId => sample.accelY,
      altitudeId => sample.altitudeM,
      verticalGId => sample.accelZ,
      _ => sample.obd?[id],
    };
  }

  /// [value] as stored, in the unit [unitFor] names for [system].
  ///
  /// Samples are stored metric-ish (mph is the one exception, as recorded), so
  /// conversion happens here at the edge and nowhere upstream, per the house
  /// rule that a display unit is never stored. Engine channels are left alone:
  /// the adapter's own unit travels in the channel's name.
  double displayValue(double value, UnitSystem system) => switch (id) {
    speedId when system == UnitSystem.metric => Speed.fromMph(value).kph,
    altitudeId when system == UnitSystem.imperial => Distance.fromMetres(
      value,
    ).feet,
    _ => value,
  };

  /// The unit [displayValue] returns, for [system].
  String unitFor(UnitSystem system) => switch (id) {
    speedId => system == UnitSystem.metric ? 'km/h' : 'mph',
    altitudeId => system == UnitSystem.imperial ? 'ft' : 'm',
    _ => unit,
  };

  /// This channel's id on the trace endpoint.
  String get traceId => switch (id) {
    speedId => 'speed',
    lateralGId => 'lat_g',
    longitudinalGId => 'long_g',
    altitudeId => 'altitude',
    verticalGId => 'accel_z',
    _ => '$_obdPrefix$id',
  };

  /// The channel a trace id names, or null for one this build cannot read.
  static PlaybackChannel? fromTraceId(String traceId) {
    for (final PlaybackChannel channel in builtIns) {
      if (channel.traceId == traceId) return channel;
    }
    if (traceId.startsWith(_obdPrefix) && traceId.length > _obdPrefix.length) {
      return PlaybackChannel.engine(traceId.substring(_obdPrefix.length));
    }
    return null;
  }

  static const String _obdPrefix = 'obd:';

  static const String speedId = 'speed';
  static const String longitudinalGId = 'accelX';
  static const String lateralGId = 'accelY';
  static const String altitudeId = 'altitudeM';
  static const String verticalGId = 'accelZ';

  /// Recorded on every session, with or without an adapter, so a lap driven
  /// before any OBD work still has something worth plotting.
  ///
  /// Labels are not localised: they are matched against persisted ids and
  /// against exported column headers, and a channel that renamed itself with
  /// the phone's locale would break both.
  static const List<PlaybackChannel> builtIns = <PlaybackChannel>[
    PlaybackChannel(id: speedId, label: 'Speed', unit: 'mph', isBuiltIn: true),
    PlaybackChannel(
      id: longitudinalGId,
      label: 'Longitudinal G',
      unit: 'g',
      isBuiltIn: true,
      decimals: 2,
    ),
    PlaybackChannel(
      id: lateralGId,
      label: 'Lateral G',
      unit: 'g',
      isBuiltIn: true,
      decimals: 2,
    ),
    PlaybackChannel(
      id: altitudeId,
      label: 'Altitude',
      unit: 'm',
      isBuiltIn: true,
      decimals: 0,
    ),
    PlaybackChannel(
      id: verticalGId,
      label: 'Vertical G',
      unit: 'g',
      isBuiltIn: true,
      decimals: 2,
    ),
  ];

  /// What a first open plots. One trace, not three — speed is the one every
  /// lap has and the one a driver reads first.
  static const List<String> defaultSelection = <String>[speedId];

  /// The most traces one plot can carry and still be read at a glance.
  ///
  /// Three, matching what every telemetry app a driver has already used
  /// offers. Above that the lines cross too often to follow one, and each
  /// series' own axis labels start stacking into each other.
  static const int maxSelected = 3;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PlaybackChannel && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'PlaybackChannel($id)';
}

/// A named combination of up to [PlaybackChannel.maxSelected] channels.
///
/// Picking three traces that answer one question together is most of the work
/// of reading a graph, and it is work a driver should not have to redo every
/// time. The set here is chosen for what Orion can actually record — no gear,
/// brake pressure or steering angle, which need a CAN bus rather than the
/// OBD-II port.
@immutable
class PlaybackPreset {
  const PlaybackPreset({required this.id, required this.channelIds});

  /// Matched to a localised label at the point of display, so the copy lives
  /// in the ARB with everything else.
  final String id;

  final List<String> channelIds;

  /// Whether every channel this preset needs was captured on the lap.
  ///
  /// A preset that would silently plot two of its three traces is worse than
  /// one shown as unavailable: the driver would read the gap as the car doing
  /// nothing rather than as data that was never logged.
  bool isAvailableIn(List<PlaybackChannel> available) {
    final Set<String> ids = <String>{
      for (final PlaybackChannel channel in available) channel.id,
    };
    return channelIds.every(ids.contains);
  }

  static const String handlingId = 'handling';
  static const String powerId = 'power';
  static const String effortId = 'effort';
  static const String temperaturesId = 'temperatures';

  /// Ordered most generally useful first.
  ///
  /// [handling] leads because it is the only one made entirely of built-ins —
  /// it works on a lap recorded before any adapter existed, which is most of
  /// them.
  static const List<PlaybackPreset> all = <PlaybackPreset>[
    PlaybackPreset(
      id: handlingId,
      channelIds: <String>[
        speedChannelId,
        lateralGChannelId,
        longitudinalGChannelId,
      ],
    ),
    PlaybackPreset(
      id: powerId,
      channelIds: <String>[speedChannelId, 'Engine RPM', 'Throttle (%)'],
    ),
    PlaybackPreset(
      id: effortId,
      channelIds: <String>['Engine RPM', 'Throttle (%)', 'Engine Load (%)'],
    ),
    PlaybackPreset(
      id: temperaturesId,
      channelIds: <String>['Coolant Temp (C)', 'Intake Air Temp (C)'],
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PlaybackPreset && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

// Aliased at top level so the const preset list above can name them; a static
// on PlaybackChannel cannot be referenced from another class's const context.
const String speedChannelId = PlaybackChannel.speedId;
const String lateralGChannelId = PlaybackChannel.lateralGId;
const String longitudinalGChannelId = PlaybackChannel.longitudinalGId;

/// Every channel this lap can offer, built-ins first.
///
/// Engine channels come from the union of keys across the lap's own samples —
/// the same rule `RaceRenderCsv` uses to decide its columns — rather than from
/// the account's current recording preferences. A lap recorded last season
/// should offer what *it* captured, not what the adapter is set to log today.
List<PlaybackChannel> channelsForLap(List<StoredSample> samples) {
  final Set<String> engine = <String>{};
  for (final StoredSample sample in samples) {
    final Map<String, double>? obd = sample.obd;
    if (obd != null) engine.addAll(obd.keys);
  }

  final List<String> sorted = engine.toList()..sort();
  return <PlaybackChannel>[
    ...PlaybackChannel.builtIns,
    for (final String name in sorted) PlaybackChannel.engine(name),
  ];
}

/// The graphs to draw for a [selection], in the driver's order.
///
/// Never empty while [available] has anything: a selection this recording
/// cannot plot, such as engine channels on a lap driven without an adapter,
/// shows speed instead of a blank panel.
List<PlaybackChannel> shownChannels(
  List<String> selection,
  List<PlaybackChannel> available,
) {
  final List<PlaybackChannel> selected = <PlaybackChannel>[
    for (final String id in selection)
      ...available.where((PlaybackChannel c) => c.id == id),
  ];
  if (selected.isNotEmpty) return selected;
  final List<PlaybackChannel> fallback = available
      .where((PlaybackChannel c) => c.id == PlaybackChannel.speedId)
      .toList();
  return fallback.isNotEmpty ? fallback : available.take(1).toList();
}

/// Engine values at every sample, with each channel's last reading carried
/// forward into the samples that follow it.
///
/// **Forward only. Never between two readings.** An engine channel is a step
/// function sampled slowly — a few readings a second across every channel — and
/// interpolating a smooth ramp between two RPM values a second apart would draw
/// a curve the car never reported. Sparse storage exists precisely so
/// `obd_update` stays a fact; inventing the gaps here would throw that away at
/// the last step.
///
/// Entries before a channel's first reading stay absent rather than being
/// back-filled, because nothing was known about it yet.
List<Map<String, double>> fillObdForward(List<StoredSample> samples) {
  final Map<String, double> carried = <String, double>{};
  return <Map<String, double>>[
    for (final StoredSample sample in samples)
      () {
        final Map<String, double>? fresh = sample.obd;
        if (fresh != null) carried.addAll(fresh);
        return Map<String, double>.unmodifiable(carried);
      }(),
  ];
}

/// One channel's value at every sample, null where nothing is known yet.
///
/// [filled] comes from [fillObdForward]; a built-in ignores it entirely.
List<double?> seriesFor(
  PlaybackChannel channel,
  List<StoredSample> samples,
  List<Map<String, double>> filled,
) {
  if (channel.isBuiltIn) {
    final List<double?> raw = <double?>[
      for (final StoredSample sample in samples) channel.valueFor(sample),
    ];
    return channel.id == PlaybackChannel.speedId ||
            channel.id == PlaybackChannel.altitudeId
        ? _betweenFixes(raw, samples)
        : raw;
  }
  return <double?>[
    for (int i = 0; i < samples.length; i++)
      i < filled.length ? filled[i][channel.id] : null,
  ];
}

/// [raw] drawn as straight lines between GPS fixes.
///
/// Samples arrive at the accelerometer's rate, around 25 Hz, but a GPS
/// channel only changes on a fix, about once a second, so every row between
/// two fixes repeats the last one and the plot draws a staircase. Each fix is
/// kept and the rows between are interpolated by time. Rows before the first
/// fix and after the last keep their recorded value. A lap with no fixes
/// flagged (older uploads) is returned as recorded.
List<double?> _betweenFixes(List<double?> raw, List<StoredSample> samples) {
  final List<int> fixes = <int>[
    for (int i = 0; i < samples.length; i++)
      if (samples[i].gpsUpdate && raw[i] != null) i,
  ];
  if (fixes.length < 2) return raw;
  final List<double?> out = List<double?>.of(raw);
  for (int f = 0; f < fixes.length - 1; f++) {
    final int a = fixes[f];
    final int b = fixes[f + 1];
    final double t0 = samples[a].elapsedS;
    final double span = samples[b].elapsedS - t0;
    if (span <= 0) continue;
    for (int i = a + 1; i < b; i++) {
      final double t = (samples[i].elapsedS - t0) / span;
      out[i] = raw[a]! + (raw[b]! - raw[a]!) * t;
    }
  }
  return out;
}
