import 'dart:math' as math;

import '../../../services/database/recorded_session.dart';

/// Recorded alongside the engine channels it is worked out from.
const String gearChannel = 'Gear';

const String _rpmChannel = 'Engine RPM';
const String _speedChannel = 'Vehicle Speed (km/h)';

/// [samples] with the gear added wherever a drive makes it plain.
///
/// Works on any car without being told which. In gear, engine speed over road
/// speed is a fixed number, so a drive's readings pile up around one value per
/// gear. The piles, tallest ratio first, are first gear, second and so on.
///
/// Numbering leans on the drive having used first, so one that never pulled
/// away from a standstill gets no gears. Nor does a car whose readings do not
/// pile up, such as one with a CVT.
///
/// Road speed has to be the car's own, read together with engine speed. GPS
/// speed trails it, and on two real drives that was enough to turn up gears
/// the car does not have.
List<RecordedSample> withGears(List<RecordedSample> samples) {
  // The car, or a channel the driver added, already says.
  if (samples.any((RecordedSample s) => s.obd?[gearChannel] != null)) {
    return samples;
  }
  final List<double> gears = findGearRatios(samples);
  if (gears.isEmpty) return samples;

  final List<int> readings = <int>[
    for (final (int index, RecordedSample s) in samples.indexed)
      if (s.obd?[_rpmChannel] != null) index,
  ];
  final List<int?> matched = <int?>[
    for (final int index in readings) _gearOf(_ratio(samples[index]), gears),
  ];

  final List<RecordedSample> result = List<RecordedSample>.of(samples);
  for (int i = 0; i < readings.length; i++) {
    final int? gear = matched[i];
    if (gear == null) continue;
    // Engine speed sweeps past other gears during a shift. A reading only
    // counts when the one before or after agrees.
    final bool agreed =
        (i > 0 && matched[i - 1] == gear) ||
        (i + 1 < matched.length && matched[i + 1] == gear);
    if (!agreed) continue;
    final RecordedSample sample = samples[readings[i]];
    result[readings[i]] = sample.withObd(<String, double>{
      ...sample.obd!,
      gearChannel: gear.toDouble(),
    });
  }
  return result;
}

/// The logarithm of engine speed over road speed for each gear the drive used,
/// first gear first. Empty when the drive does not make them plain.
List<double> findGearRatios(List<RecordedSample> samples) {
  final bool pulledAway = samples.any(
    (RecordedSample s) =>
        (s.obd?[_speedChannel] ?? double.infinity) < _standstillKmh,
  );
  if (!pulledAway) return const <double>[];

  final List<double> ratios = <double>[
    for (final RecordedSample sample in samples) ?_ratio(sample),
  ]..sort();

  final List<({double ratio, int count})> piles =
      <({double ratio, int count})>[];
  List<double> left = ratios;
  while (left.length >= _fewestReadings) {
    final (int start, int end) = _densest(left);
    final int count = end - start;
    if (count < _fewestReadings) break;
    final double centre = left[start + count ~/ 2];
    // A gear stands clear of what is around it. A CVT, or a slipping clutch,
    // spreads evenly instead.
    final int around = ratios
        .where((double r) => (r - centre).abs() <= _pileWidth * 1.5)
        .length;
    if (around <= count * 1.4) piles.add((ratio: centre, count: count));
    left = <double>[
      for (final double r in left)
        if ((r - centre).abs() > _pileWidth) r,
    ];
  }

  // Shifts leave small piles beside the real ones. A rarely used gear is just
  // as small, but it does not sit this close to a neighbour.
  final int few = ratios.length ~/ 100;
  final List<double> found = <double>[
    for (final ({double ratio, int count}) pile in piles)
      if (pile.count >= few ||
          !piles.any(
            (({double ratio, int count}) other) =>
                other.count > pile.count &&
                (other.ratio - pile.ratio).abs() < _closeGears,
          ))
        pile.ratio,
  ]..sort((double a, double b) => b.compareTo(a));

  if (found.length < 2) return const <double>[];
  for (int i = 1; i < found.length; i++) {
    // Too big a step for neighbours, so one between them went unseen and
    // every number after it would be wrong.
    if (found[i - 1] - found[i] > _widestStep) return const <double>[];
  }
  return found;
}

/// The run of sorted [values] within one pile's width that holds the most.
(int, int) _densest(List<double> values) {
  int bestStart = 0;
  int bestEnd = 0;
  int start = 0;
  for (int end = 1; end <= values.length; end++) {
    while (values[end - 1] - values[start] > _pileWidth) {
      start++;
    }
    if (end - start > bestEnd - bestStart) {
      bestStart = start;
      bestEnd = end;
    }
  }
  return (bestStart, bestEnd);
}

double? _ratio(RecordedSample sample) {
  final double? rpm = sample.obd?[_rpmChannel];
  final double? speed = sample.obd?[_speedChannel];
  // Slower than this the clutch is often slipping or down.
  if (rpm == null || speed == null || rpm < 1000 || speed < 13) return null;
  return math.log(rpm / speed);
}

int? _gearOf(double? ratio, List<double> gears) {
  if (ratio == null) return null;
  for (final (int index, double gear) in gears.indexed) {
    if ((ratio - gear).abs() <= _pileWidth) return index + 1;
  }
  return null;
}

const double _standstillKmh = 8;
const int _fewestReadings = 5;

/// All of these are differences between logarithms, so 0.08 is about 8%.
const double _pileWidth = 0.08;
const double _closeGears = 0.2;
const double _widestStep = 0.75;
