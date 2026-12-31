import 'package:flutter/foundation.dart';

/// An engine channel's name as it is shown, and the unit it is in.
///
/// A channel is recorded under whatever its source called it: 'Coolant Temp
/// (C)' from our adapter, 'Engine coolant temperature (℉)' from Car Scanner,
/// 'Coolant_Temperature' from a data logger. The recorded name stays the key
/// everywhere, exported files included; this is only what a driver reads.
///
/// Not localised, like the phone's own channels in `PlaybackChannel`.
@immutable
class ChannelName {
  const ChannelName({required this.short, required this.own, this.unit = ''});

  /// Kept once worked out: playback asks on every frame.
  factory ChannelName.of(String recorded) =>
      _read[recorded] ??= ChannelName._parse(recorded);

  factory ChannelName._parse(String recorded) {
    final (String bare, String unit) = _splitUnit(
      recorded.replaceAll(RegExp(r'[\s_]+'), ' ').trim(),
    );
    final String own = bare.isEmpty ? recorded : _tidied(recorded, bare);
    final String key = _keyOf(bare);
    for (final (RegExp pattern, String label) in _known) {
      if (!pattern.hasMatch(key)) continue;
      return ChannelName(
        short: label,
        own: own,
        unit: switch (label) {
          // The name says it already.
          _rpm => '',
          // Our own adapter's one channel with a unit its name leaves out.
          _ when recorded == 'Engine Oil Temperature' => '°C',
          _ => unit,
        },
      );
    }
    return ChannelName(short: own, own: own, unit: unit);
  }

  /// The same few words for the same reading, whatever recorded it. A name
  /// not known here is [own].
  final String short;

  /// The recorded name without its unit and underscores, for telling apart
  /// two channels that share a [short] name.
  final String own;

  /// As written beside a figure. Empty when the source did not say: guessing
  /// °C for a file in °F would be worse than showing none.
  final String unit;

  static final Map<String, ChannelName> _read = <String, ChannelName>{};

  /// [unit] as written beside a figure, or null for one not known here.
  static String? unitFrom(String unit) => _units[unit.trim().toLowerCase()];

  static final RegExp _bracketsAtEnd = RegExp(r'\s*[(\[]([^()\[\]]*)[)\]]\s*$');
  static final RegExp _brackets = RegExp(r'[(\[][^()\[\]]*[)\]]');

  /// Units some loggers write with no brackets. Only those that cannot be
  /// the end of a name: 'Throttle Position C' is a third sensor.
  static final RegExp _bareUnitAtEnd = RegExp(
    r'\s*(%|[°℃℉][cf]?)$|\s(deg[cf]|kpa|psi|mph|kmh|km/h|kph|nm|hp|kw|lb-ft|g/s)$'
    r'|(?<=\btemp|\btemperature)\s([cf])$',
    caseSensitive: false,
  );

  static (String, String) _splitUnit(String name) {
    final Match? match =
        _bracketsAtEnd.firstMatch(name) ?? _bareUnitAtEnd.firstMatch(name);
    if (match == null || match.start == 0) return (name, '');
    final String? unit = unitFrom(
      match[0]!.replaceAll(RegExp(r'[()\[\]]'), ''),
    );
    return unit == null ? (name, '') : (name.substring(0, match.start), unit);
  }

  /// [bare] with the longest words cut short. A logger that cannot use spaces
  /// writes 'Throttle_Pedal'; abbreviations keep their capitals.
  static String _tidied(String recorded, String bare) {
    final List<String> words = bare.split(' ');
    return <String>[
          for (final (int i, String word) in words.indexed)
            if (!recorded.contains('_') || word == word.toUpperCase())
              word
            else if (i == 0)
              word[0].toUpperCase() + word.substring(1)
            else
              word.toLowerCase(),
        ]
        .join(' ')
        .replaceAllMapped(
          RegExp(r'\b(temp)erature\b|\b(press)ure\b', caseSensitive: false),
          (Match m) => m[1] ?? m[2]!,
        );
  }

  /// What [_known] is matched against: lower case, one spelling per word, and
  /// no words that say nothing about which reading it is.
  static String _keyOf(String bare) => bare
      .replaceAll(_brackets, ' ')
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\btemperature\b'), 'temp')
      .replaceAll(RegExp(r'\bpressure\b'), 'press')
      .replaceAll(RegExp(r'\btyre\b'), 'tire')
      .replaceAll(RegExp(r'\bbraking\b'), 'brake')
      .replaceAll(
        RegExp(r'\b(position|calculated|calc|indicated|current|sensor)\b'),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static const String _rpm = 'RPM';

  /// Whole names only, so 'Throttle Position B' keeps its B.
  static final List<(RegExp, String)> _known = <(RegExp, String)>[
    for (final (String pattern, String label) in <(String, String)>[
      (r'(engine )?(rpm|speed rpm|revs)|engine speed', _rpm),
      (r'(vehicle|car|obd) speed', 'Car speed'),
      (r'vehicle acceleration', 'Accel'),
      (r'(absolute )?throttle', 'Throttle'),
      (r'(throttle|accelerator|gas) pedal|accelerator', 'Pedal'),
      (r'brake( pedal)?', 'Brake'),
      (r'brake press', 'Brake press'),
      (r'(brake press front|front brake press)', 'Brake press F'),
      (r'(brake press rear|rear brake press)', 'Brake press R'),
      (r'clutch( pedal)?', 'Clutch'),
      (r'steering( wheel)?( angle)?', 'Steering'),
      (r'(engaged |transmission )?gear', 'Gear'),
      (r'(engine )?coolant( temp)?|water temp', 'Coolant'),
      (r'(coolant|water) press', 'Coolant press'),
      (r'(engine )?oil temp', 'Oil temp'),
      (r'(engine )?oil press', 'Oil press'),
      (r'(intake|inlet)( air)? temp|iat', 'Intake temp'),
      (r'(outside|ambient)( air)? temp', 'Outside temp'),
      (r'exhaust( gas)? temp|egt', 'Exhaust temp'),
      (r'(cylinder )?head temp|cht', 'Head temp'),
      (r'(engine )?power', 'Power'),
      (r'(actual )?(engine )?(percent )?torque', 'Torque'),
      (r'(engine )?reference torque', 'Ref torque'),
      (r'(engine )?load', 'Load'),
      (r'boost( press)?|manifold relative press', 'Boost'),
      (r'(intake )?manifold( absolute)? press', 'Manifold'),
      (r'(barometric|atmospheric) press', 'Barometer'),
      (r'maf( air flow rate)?|mass air flow( rate)?', 'Air flow'),
      (r'air fuel ratio|afr', 'AFR'),
      (r'(target|commanded) (air fuel ratio|afr)', 'Target AFR'),
      (r'short( term)? fuel trim( bank 1)?', 'Short trim'),
      (r'long( term)? fuel trim( bank 1)?', 'Long trim'),
      (r'short( term)? fuel trim bank 2', 'Short trim 2'),
      (r'long( term)? fuel trim bank 2', 'Long trim 2'),
      (r'(ignition )?timing( advance)?', 'Timing'),
      (r'fuel( level)?', 'Fuel'),
      (r'fuel press', 'Fuel press'),
      (r'(engine )?fuel (rate|consumption)', 'Fuel use'),
      (r'(battery|control module) voltage', 'Battery'),
      (r'tire press front left', 'Tire FL'),
      (r'tire press front right', 'Tire FR'),
      (r'tire press rear left', 'Tire RL'),
      (r'tire press rear right', 'Tire RR'),
    ])
      (RegExp('^(?:$pattern)\$'), label),
  ];

  static const Map<String, String> _units = <String, String>{
    '%': '%',
    'c': '°C',
    '°c': '°C',
    'degc': '°C',
    'deg c': '°C',
    'celsius': '°C',
    '℃': '°C',
    'f': '°F',
    '°f': '°F',
    'degf': '°F',
    'deg f': '°F',
    'fahrenheit': '°F',
    '℉': '°F',
    'rpm': 'rpm',
    '1/min': 'rpm',
    'mph': 'mph',
    'km/h': 'km/h',
    'kmh': 'km/h',
    'kph': 'km/h',
    'm/s': 'm/s',
    'hp': 'hp',
    'bhp': 'hp',
    'kw': 'kW',
    'nm': 'Nm',
    'n·m': 'Nm',
    'lb-ft': 'lb-ft',
    'ft-lb': 'lb-ft',
    'lb·ft': 'lb-ft',
    'psi': 'psi',
    'kpa': 'kPa',
    'mbar': 'mbar',
    'bar': 'bar',
    'inhg': 'inHg',
    'v': 'V',
    'volts': 'V',
    'g': 'g',
    'g/s': 'g/s',
    'l/h': 'L/h',
    'deg': '°',
    'degrees': '°',
    '°': '°',
  };
}
