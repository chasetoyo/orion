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
        // Read off the end of the name when it is there: see [unitFor].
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

  /// The least range a graph or colour scale of this channel may cover, in
  /// stored units.
  ///
  /// A scale fitted to the data alone blows a parked car's sensor noise up to
  /// full height. An engine channel's unit is only known when it is a
  /// percentage; the rest go by [peak], the largest magnitude recorded.
  double minSpan(double peak) => switch (id) {
    speedId => 10,
    longitudinalGId || lateralGId || verticalGId => 0.5,
    altitudeId => 10,
    _ when id.contains('%') => 10,
    _ => peak * 0.1,
  };

  /// [label] as words. A logger that cannot use spaces writes
  /// 'Throttle_Pedal'; abbreviations keep their capitals.
  String get title {
    if (!label.contains('_')) return label;
    final List<String> words = label
        .split(RegExp(r'[\s_]+'))
        .where((String w) => w.isNotEmpty)
        .toList();
    return <String>[
      for (final (int i, String word) in words.indexed)
        if (word == word.toUpperCase())
          word
        else if (i == 0)
          word[0].toUpperCase() + word.substring(1)
        else
          word.toLowerCase(),
    ].join(' ');
  }

  /// [title] beside a reading, which brings its own unit.
  String get name =>
      (_namedUnit == null ? title : title.replaceFirst(_unitAtEnd, ''))
          .replaceAll(RegExp(r'\s*\(%\)'), '');

  /// The unit an engine channel's name ends in, or null when what is in the
  /// brackets is not one: 'Power (from Torque and RPM)' is all name.
  String? get _namedUnit => isBuiltIn
      ? null
      : _units[_unitAtEnd.firstMatch(title)?.group(1)?.trim().toLowerCase()];

  static final RegExp _unitAtEnd = RegExp(r'\s*\(([^()]*)\)\s*$');

  /// Units loggers put after a name, as they are written beside a reading.
  static const Map<String, String> _units = <String, String>{
    '%': '%',
    'c': '\u00b0C',
    '\u00b0c': '\u00b0C',
    '\u2103': '\u00b0C',
    'f': '\u00b0F',
    '\u00b0f': '\u00b0F',
    '\u2109': '\u00b0F',
    'rpm': 'rpm',
    'mph': 'mph',
    'km/h': 'km/h',
    'kph': 'km/h',
    'hp': 'hp',
    'kw': 'kW',
    'nm': 'Nm',
    'lb-ft': 'lb-ft',
    'ft-lb': 'lb-ft',
    'psi': 'psi',
    'kpa': 'kPa',
    'bar': 'bar',
    'inhg': 'inHg',
    'v': 'V',
    'g/s': 'g/s',
  };

  /// The unit [displayValue] returns, for [system].
  String unitFor(UnitSystem system) => switch (id) {
    speedId => system == UnitSystem.metric ? 'km/h' : 'mph',
    altitudeId => system == UnitSystem.imperial ? 'ft' : 'm',
    _ when id.contains('%') => '%',
    _ => _namedUnit ?? unit,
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
  static const String gapId = 'gap';

  /// The time between two laps, which is picked and stacked like a channel
  /// but belongs to neither lap. Only offered while two are compared.
  static const PlaybackChannel gap = PlaybackChannel(
    id: gapId,
    label: 'Gap',
    unit: 's',
    isBuiltIn: true,
    decimals: 2,
  );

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

/// Something worth graphing, whatever the recording calls it.
///
/// The phone's own channels have fixed ids, but an engine channel is named by
/// whatever logged it: 'Engine RPM' from our adapter, 'Engine Speed (RPM)' or
/// 'Engine_Speed' from an imported file, anything at all when typed by hand.
/// Presets ask for a signal rather than a name so they work on all of them.
enum PlaybackSignal {
  speed.builtIn(PlaybackChannel.speedId),
  lateralG.builtIn(PlaybackChannel.lateralGId),
  longitudinalG.builtIn(PlaybackChannel.longitudinalGId),
  verticalG.builtIn(PlaybackChannel.verticalGId),
  altitude.builtIn(PlaybackChannel.altitudeId),
  rpm.engine(r'\brpm\b|\bengine speed\b'),
  gear.engine(r'^(current |engaged |transmission )?gear( position)?$'),
  throttle.engine(r'throttle|accelerator'),
  brake.engine(r'\bbrake\b(?!.*temp)'),
  steering.engine(r'\bsteering\b'),
  boost.engine(r'\bboost\b|manifold.*pressure'),
  enginePower.engine(r'^(engine )?power$'),
  engineLoad.engine(r'\bload\b'),
  oilTemp.engine(r'^(engine )?oil temp'),
  coolantTemp.engine(r'^(engine )?coolant( temp|$)|^water temp'),
  intakeTemp.engine(r'(intake|inlet|charge).*temp|^air temp');

  const PlaybackSignal.builtIn(String this._builtInId) : _pattern = null;
  const PlaybackSignal.engine(String this._pattern) : _builtInId = null;

  final String? _builtInId;

  /// Matched against [_plainName].
  final String? _pattern;

  bool matches(PlaybackChannel channel) => switch (_pattern) {
    null => channel.id == _builtInId,
    final String pattern =>
      !channel.isBuiltIn && RegExp(pattern).hasMatch(_plainName(channel.id)),
  };

  /// The engine signal [channelId] carries, or null for one not known here.
  static PlaybackSignal? ofEngineChannel(String channelId) {
    final PlaybackChannel channel = PlaybackChannel.engine(channelId);
    return values.where((PlaybackSignal s) => s.matches(channel)).firstOrNull;
  }

  /// The name without its unit, which would otherwise match on its own:
  /// 'Power (from Torque and RPM)' is not engine speed.
  static String _plainName(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'[\s_]+'), ' ')
      .trim();
}

/// A named combination of up to [PlaybackChannel.maxSelected] channels.
///
/// Picking three traces that answer one question together is most of the work
/// of reading a graph, and it is work a driver should not have to redo every
/// time. What a recording holds varies by car and logger, so a preset is a
/// wish list: [resolve] plots the first three signals the lap really has.
@immutable
class PlaybackPreset {
  const PlaybackPreset({
    required this.id,
    required this.signals,
    this.needs = const <PlaybackSignal>[],
  });

  /// Matched to a localised label at the point of display, so the copy lives
  /// in the ARB with everything else.
  final String id;

  /// Most useful first, with stand-ins at the end.
  final List<PlaybackSignal> signals;

  /// Without these the preset no longer answers its question.
  final List<PlaybackSignal> needs;

  /// The channels this preset plots on a lap with [available], top lane
  /// first. Empty when the lap cannot answer the question, which includes
  /// having only one of the signals: a preset is a comparison.
  List<PlaybackChannel> resolve(List<PlaybackChannel> available) {
    // A lap can hold both a throttle and an accelerator pedal; the one that
    // carries the signal's own name wins.
    PlaybackChannel? find(PlaybackSignal signal) {
      final Iterable<PlaybackChannel> matching = available.where(
        signal.matches,
      );
      return matching
              .where(
                (PlaybackChannel c) => c.id.toLowerCase().contains(signal.name),
              )
              .firstOrNull ??
          matching.firstOrNull;
    }

    if (needs.any((PlaybackSignal s) => find(s) == null)) {
      return const <PlaybackChannel>[];
    }
    final List<PlaybackChannel> found = <PlaybackChannel>[
      for (final PlaybackSignal signal in signals) ?find(signal),
    ];
    if (found.length < 2) return const <PlaybackChannel>[];
    return found.take(PlaybackChannel.maxSelected).toList();
  }

  static const String drivingId = 'driving';
  static const String turnsId = 'turns';
  static const String engineId = 'engine';
  static const String handlingId = 'handling';
  static const String shiftingId = 'shifting';
  static const String inputsId = 'inputs';
  static const String powerId = 'power';
  static const String temperaturesId = 'temperatures';
  static const String elevationId = 'elevation';

  /// The three a lap is read by, on its Graphs view. Turns needs nothing but
  /// the phone, so every lap has at least that one.
  static const List<PlaybackPreset> forLap = <PlaybackPreset>[
    PlaybackPreset(
      id: drivingId,
      needs: <PlaybackSignal>[PlaybackSignal.speed],
      signals: <PlaybackSignal>[
        PlaybackSignal.speed,
        PlaybackSignal.throttle,
        PlaybackSignal.rpm,
      ],
    ),
    PlaybackPreset(
      id: turnsId,
      needs: <PlaybackSignal>[PlaybackSignal.lateralG],
      signals: <PlaybackSignal>[
        PlaybackSignal.speed,
        PlaybackSignal.lateralG,
        PlaybackSignal.longitudinalG,
      ],
    ),
    PlaybackPreset(
      id: engineId,
      needs: <PlaybackSignal>[PlaybackSignal.rpm],
      signals: <PlaybackSignal>[
        PlaybackSignal.rpm,
        PlaybackSignal.oilTemp,
        PlaybackSignal.coolantTemp,
        PlaybackSignal.intakeTemp,
        PlaybackSignal.boost,
      ],
    ),
  ];

  /// For a whole drive.
  ///
  /// Ordered most generally useful first. Handling and elevation need nothing
  /// but the phone, so every lap has something to offer.
  static const List<PlaybackPreset> all = <PlaybackPreset>[
    PlaybackPreset(
      id: handlingId,
      needs: <PlaybackSignal>[PlaybackSignal.lateralG],
      signals: <PlaybackSignal>[
        PlaybackSignal.speed,
        PlaybackSignal.lateralG,
        PlaybackSignal.longitudinalG,
      ],
    ),
    PlaybackPreset(
      id: shiftingId,
      needs: <PlaybackSignal>[PlaybackSignal.rpm],
      signals: <PlaybackSignal>[
        PlaybackSignal.speed,
        PlaybackSignal.rpm,
        PlaybackSignal.gear,
      ],
    ),
    PlaybackPreset(
      id: inputsId,
      needs: <PlaybackSignal>[PlaybackSignal.throttle],
      signals: <PlaybackSignal>[
        PlaybackSignal.throttle,
        PlaybackSignal.brake,
        PlaybackSignal.steering,
        PlaybackSignal.speed,
        // Shows the braking on a car that logs no brake channel.
        PlaybackSignal.longitudinalG,
      ],
    ),
    PlaybackPreset(
      id: powerId,
      needs: <PlaybackSignal>[PlaybackSignal.rpm, PlaybackSignal.throttle],
      signals: <PlaybackSignal>[
        PlaybackSignal.rpm,
        PlaybackSignal.throttle,
        PlaybackSignal.enginePower,
        PlaybackSignal.boost,
        PlaybackSignal.engineLoad,
      ],
    ),
    PlaybackPreset(
      id: temperaturesId,
      signals: <PlaybackSignal>[
        PlaybackSignal.oilTemp,
        PlaybackSignal.coolantTemp,
        PlaybackSignal.intakeTemp,
      ],
    ),
    PlaybackPreset(
      id: elevationId,
      needs: <PlaybackSignal>[PlaybackSignal.altitude],
      signals: <PlaybackSignal>[
        PlaybackSignal.speed,
        PlaybackSignal.altitude,
        PlaybackSignal.verticalG,
      ],
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PlaybackPreset && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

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

  // Phone GPS has no accelerometer, so its samples all carry the same default
  // vertical G. Offering that would plot a flat line that means nothing.
  final bool hasVerticalG = samples.any(
    (StoredSample s) => s.accelZ != samples.first.accelZ,
  );

  final List<String> sorted = engine.toList()..sort();
  return <PlaybackChannel>[
    for (final PlaybackChannel channel in PlaybackChannel.builtIns)
      if (channel.id != PlaybackChannel.verticalGId || hasVerticalG) channel,
    for (final String name in sorted) PlaybackChannel.engine(name),
  ];
}

/// [graphs] with [id] turned on or off. A new one goes to the bottom, so the
/// graphs already picked keep their places.
///
/// With all [PlaybackChannel.maxSelected] taken another is not added. The
/// lists show the rest as unavailable until one is turned off.
List<String> toggledGraphs(List<String> graphs, String id) =>
    graphs.contains(id)
    ? <String>[
        for (final String other in graphs)
          if (other != id) other,
      ]
    : graphs.length >= PlaybackChannel.maxSelected
    ? graphs
    : <String>[...graphs, id];

/// The graphs to draw for a [selection], in the driver's order.
///
/// Empty only when the driver cleared every graph. A selection this recording
/// cannot plot, such as engine channels on a lap driven without an adapter,
/// shows speed instead: that blank panel was not asked for.
List<PlaybackChannel> shownChannels(
  List<String> selection,
  List<PlaybackChannel> available,
) {
  if (selection.isEmpty) return const <PlaybackChannel>[];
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
