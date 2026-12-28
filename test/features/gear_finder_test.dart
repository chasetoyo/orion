import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/lap_timer/application/gear_finder.dart';
import 'package:orion/services/database/recorded_session.dart';

RecordedSample _sample(double rpm, double kmh, {double? gear}) =>
    RecordedSample(
      lapNumber: 0,
      elapsedS: 0,
      lat: 0,
      lng: 0,
      recordedAt: DateTime.utc(2026),
      obd: <String, double>{
        'Engine RPM': rpm,
        'Vehicle Speed (km/h)': kmh.roundToDouble(),
        gearChannel: ?gear,
      },
      obdUpdate: true,
    );

void main() {
  // Engine speed per km/h in each gear, from a BRZ and a shorter, five-speed
  // hatchback.
  const List<double> brz = <double>[129, 78, 55, 43, 35.5, 27.3];
  const List<double> hatchback = <double>[118, 64, 43, 32, 26];

  /// Pulls away and holds each of [gears] for [readings] readings.
  List<RecordedSample> drive(
    List<double> ratios,
    List<int> gears, {
    int readings = 40,
  }) => <RecordedSample>[
    _sample(900, 0),
    for (final int gear in gears)
      for (int i = 0; i < readings; i++)
        _sample(
          (2500 + i * 90) * (1 + 0.01 * math.sin(i)),
          (2500 + i * 90) / ratios[gear - 1],
        ),
  ];

  List<double?> gearsOf(List<RecordedSample> samples) => <double?>[
    for (final RecordedSample s in withGears(samples)) s.obd?[gearChannel],
  ];

  test('numbers the gears of cars it knows nothing about', () {
    for (final List<double> car in <List<double>>[brz, hatchback]) {
      final List<int> used = <int>[
        for (int gear = 1; gear <= car.length; gear++) gear,
      ];
      expect(gearsOf(drive(car, used)), <double?>[
        null,
        for (final int gear in used)
          for (int i = 0; i < 40; i++) gear.toDouble(),
      ]);
    }
  });

  test('a brief first gear still counts', () {
    final List<RecordedSample> samples = <RecordedSample>[
      ...drive(brz, <int>[1], readings: 8),
      ...drive(brz, <int>[2, 3, 4], readings: 300),
    ];
    expect(gearsOf(samples).last, 4);
  });

  test('a reading on its own during a shift is no gear', () {
    final List<RecordedSample> samples = <RecordedSample>[
      ...drive(brz, <int>[1, 2, 3, 4]),
      _sample(4000, 4000 / brz[2]),
      ...drive(brz, <int>[2]).skip(1),
    ];
    expect(gearsOf(samples)[161], isNull);
  });

  test('a few readings piled up between gears are not a gear', () {
    final List<RecordedSample> samples = <RecordedSample>[
      ...drive(brz, <int>[1, 2, 3, 4], readings: 300),
      // The same wrong ratio six times over, as repeated downshifts leave.
      for (int i = 0; i < 6; i++) _sample(4850, 100),
    ];
    expect(findGearRatios(samples), hasLength(4));
  });

  test('stays quiet rather than guess', () {
    // Third to sixth from a rolling start: nothing says which is first.
    expect(findGearRatios(drive(brz, <int>[3, 4, 5]).sublist(1)), isEmpty);
    // First, then fourth: the ones between were never seen.
    expect(findGearRatios(drive(brz, <int>[1, 4])), isEmpty);
    // A CVT, sweeping through every ratio.
    expect(
      findGearRatios(<RecordedSample>[
        _sample(900, 0),
        for (int i = 0; i < 1000; i++)
          _sample(4000, 4000 / (130 * math.pow(0.2, i / 1000))),
      ]),
      isEmpty,
    );
  });

  test('leaves a car that reports its own gear alone', () {
    final List<RecordedSample> samples = <RecordedSample>[
      ...drive(brz, <int>[1, 2, 3]),
      _sample(3000, 40, gear: 5),
    ];
    expect(withGears(samples), same(samples));
  });

  test('needs the car\'s own speed, not only GPS', () {
    final List<RecordedSample> samples = <RecordedSample>[
      RecordedSample(
        lapNumber: 0,
        elapsedS: 0,
        lat: 0,
        lng: 0,
        speedMph: 40,
        recordedAt: DateTime.utc(2026),
        obd: const <String, double>{'Engine RPM': 3000},
        obdUpdate: true,
      ),
    ];
    expect(withGears(samples), same(samples));
  });
}
