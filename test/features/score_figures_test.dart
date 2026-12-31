import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/corner_speeds.dart';
import 'package:orion/features/sessions/application/lap_load.dart';
import 'package:orion/features/sessions/application/pace_days.dart';
import 'package:orion/features/sessions/application/sector_times.dart';
import 'package:orion/features/sessions/presentation/widgets/graph_scale.dart';
import 'package:orion/features/sessions/presentation/widgets/speed_chart.dart';
import 'package:orion/features/sessions/presentation/widgets/time_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/l10n/generated/app_strings_en.dart';
import 'package:orion/services/api/models/driver_history.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/database/stored_session.dart';

void main() {
  test('a day keeps its best, and each delta is against what came before', () {
    Map<String, Object?> point(String id, DateTime at, int ms) =>
        <String, Object?>{
          'session_id': id,
          'session_date': at.toUtc().toIso8601String(),
          'best_lap_ms': ms,
          'lap_id': id,
          'clean_lap_count': 5,
        };
    final List<PaceDay> days = paceDays(
      ApiProgress.fromJson(<String, Object?>{
        'track_config_id': 'c',
        'points': <Map<String, Object?>>[
          point('a', DateTime(2026, 5, 2, 9), 90_000),
          point('b', DateTime(2026, 6, 1, 9), 89_000),
          // Late the same evening, by the driver's clock.
          point('c', DateTime(2026, 6, 1, 23, 30), 89_400),
        ],
      }),
    );

    expect(
      <int>[for (final PaceDay d in days) d.bestMs],
      <int>[90_000, 89_000],
    );
    expect(
      <int?>[for (final PaceDay d in days) d.deltaMs],
      <int?>[null, -1000],
    );
    expect(
      <int?>[for (final PaceSession s in days.last.sessions) s.deltaMs],
      <int?>[-1000, 400],
    );
  });

  test('sector averages use the clean laps and the graph keeps the rest', () {
    final List<SectorTimes> sectors = sectorTimes(
      ApiSessionSegments.fromJson(<String, Object?>{
        'session_id': 's',
        'segment_count': 1,
        'segments': <Map<String, Object?>>[
          for (final (int lap, int ms) in <(int, int)>[
            (1, 31_000),
            (2, 30_000),
            (3, 45_000),
            (4, 29_000),
            (5, 28_000),
          ])
            <String, Object?>{
              'lap_number': lap,
              'segment_index': 0,
              'duration_ms': ms,
            },
        ],
      }),
      cleanLaps: <int>{1, 2, 4, 5},
    );

    final SectorTimes s = sectors.single;
    expect(s.byLap, hasLength(5));
    expect((s.bestMs, s.worstMs, s.meanMs), (28_000, 31_000, 29_500));
    expect(s.lostMs(4), 1000);
    expect(s.lostMs(9), isNull);
    expect(s.changeMs(2), -2000);
    expect(s.changeMs(3), isNull);
  });

  test('corner speeds rank by the range between clean laps', () {
    final List<CornerSpeedRange> ranges = cornerSpeedRanges(
      ApiSessionCorners.fromJson(<String, Object?>{
        'session_id': 's',
        'corners': <Map<String, Object?>>[
          for (final (int lap, int corner, double mph) in <(int, int, double)>[
            (1, 0, 50),
            (2, 0, 52),
            (3, 0, 20),
            (1, 1, 60),
            (2, 1, 66),
          ])
            <String, Object?>{
              'lap_number': lap,
              'corner_index': corner,
              'min_speed_mph': mph,
            },
        ],
      }),
      cleanLaps: <int>{1, 2},
    );
    expect(
      <int>[for (final CornerSpeedRange r in ranges) r.number],
      <int>[2, 1],
    );
    expect(
      <double>[for (final CornerSpeedRange r in ranges) r.gapMph],
      <double>[6, 2],
    );
  });

  group('lap load', () {
    ApiSessionGg gg(Map<String, Object?> json) =>
        ApiSessionGg.fromJson(<String, Object?>{'session_id': 's', ...json});

    // Ten seconds braking at 1 g, then ten accelerating at 0.5 g.
    final List<StoredSample> samples = <StoredSample>[
      for (int i = 0; i <= 200; i++)
        StoredSample(
          id: '$i',
          sessionId: 's',
          lapNumber: 1,
          elapsedS: 50 + i / 10,
          lat: 39 + i * 0.0001,
          lng: -104,
          accelX: i <= 100 ? -1 : 0.5,
        ),
    ];

    test('splits the time by what the car was doing', () {
      final LapLoad load = lapLoad(
        samples,
        gg: gg(<String, Object?>{'aligned': true}),
        segments: const <ApiLapSegment>[],
      )!;
      final Map<LoadKind, LoadTrace> by = <LoadKind, LoadTrace>{
        for (final LoadTrace t in load.traces) t.kind: t,
      };
      expect(by[LoadKind.braking]!.share, closeTo(0.5, 0.02));
      expect(by[LoadKind.accelerating]!.share, closeTo(0.5, 0.02));
      expect(by[LoadKind.cornering]!.share, 0);
      expect(by[LoadKind.braking]!.peakG, closeTo(1, 0.001));
    });

    test('turns the device round to face the way the car does', () {
      final LapLoad load = lapLoad(
        samples,
        // A quarter turn: what the device felt along itself is across the car.
        gg: gg(<String, Object?>{'aligned': true, 'rotation_rad': math.pi / 2}),
        segments: const <ApiLapSegment>[],
      )!;
      expect(load.traces[LoadKind.cornering.index].share, closeTo(1, 0.02));
      expect(load.traces[LoadKind.braking.index].share, 0);
    });

    test('says nothing when the device could not be lined up', () {
      expect(
        lapLoad(
          samples,
          gg: gg(<String, Object?>{'aligned': false}),
          segments: const <ApiLapSegment>[],
        ),
        isNull,
      );
    });
  });

  test('time lost is marked at a few round amounts, nought among them', () {
    expect(lossTicks(0, 2830), <int>[0, 1000, 2000]);
    expect(lossTicks(-150, 420), <int>[0, 200, 400]);
    expect(lossTicks(0, 280, lines: 3), <int>[0, 100, 200]);
    expect(lossTicks(0, 7400, lines: 3), <int>[0, 5000]);
    final AppStrings strings = AppStringsEn();
    expect(lossTickLabel(strings, 0), '0');
    expect(lossTickLabel(strings, 2000), '2s');
    expect(lossTickLabel(strings, -500), '−0.5s');
  });

  test('axes carry two to four round figures', () {
    expect(timeAxisTicks(127_960, 132_100), <int>[128_000, 130_000, 132_000]);
    expect(speedAxisTicks(36, 120), <int>[40, 80, 120]);
  });
}
