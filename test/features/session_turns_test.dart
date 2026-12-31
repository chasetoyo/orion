import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/driving_line.dart';
import 'package:orion/features/sessions/application/lap_trace.dart';
import 'package:orion/features/sessions/application/lap_turns.dart';
import 'package:orion/features/sessions/application/sector_spans.dart';
import 'package:orion/features/sessions/application/session_time_lost.dart';
import 'package:orion/features/sessions/application/session_turns.dart';
import 'package:orion/features/sessions/application/turn_pass.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/stored_session.dart';

import '../support/driven_laps.dart';

void main() {
  final Circuit circuit = Circuit();
  final DrivingLine line = DrivingLine.of(circuit.config())!;

  /// How much of its speed each lap gives away in which turn.
  const Map<int, Map<int, double>> driven = <int, Map<int, double>>{
    1: <int, double>{1: 0.10, 2: 0.10, 4: 0.12},
    2: <int, double>{2: 0.14, 4: 0.10},
    3: <int, double>{1: 0.02, 4: 0.12, 5: 0.05},
    4: <int, double>{2: 0.12, 3: 0.04},
    5: <int, double>{4: 0.11, 6: 0.06},
  };

  Map<int, LapTrace> traces({
    double everyS = 0.1,
    double noiseM = 0,
    double wide = 0,
  }) => <int, LapTrace>{
    for (final MapEntry<int, Map<int, double>> lap in driven.entries)
      lap.key: line.trace(
        circuit.lap(
          lap.key,
          slow: lap.value,
          startS: lap.key * 100,
          everyS: everyS,
          noiseM: noiseM,
          wide: lap.key.isEven ? wide : -wide,
        ),
      )!,
  };

  /// The true time a lap took through a turn, in milliseconds.
  double truth(int lap, TurnStretch t) =>
      (circuit.secondsTo(t.endM, driven[lap]!) -
          circuit.secondsTo(t.startM, driven[lap]!)) *
      1000;

  test('turns run in lap order from the start line, and share out the lap', () {
    expect(
      <int>[for (final TurnStretch t in line.turns) t.number],
      <int>[1, 2, 3, 4, 5, 6],
    );
    expect(line.lengthM, closeTo(circuit.lengthM, 5));
    expect(line.turns.first.startM, 0);
    expect(line.turns.last.endM, line.lengthM);
    for (final TurnStretch t in line.turns) {
      expect(
        t.apexM,
        closeTo(circuit.metresOf(Circuit.apexShare(t.number)), 3),
      );
    }
  });

  test('a line stored against the lap is turned round', () {
    final DrivingLine turned = DrivingLine.of(circuit.config(backwards: true))!;
    expect(turned.turns.first.apexM, closeTo(line.turns.first.apexM, 3));
    expect(turned.trace(circuit.lap(1)), isNotNull);
  });

  test('time in a turn is right for a lap that ran wide', () {
    final Map<int, LapTrace> placed = traces(noiseM: 0.5, wide: 4);
    for (final int lap in driven.keys) {
      for (final TurnStretch t in line.turns) {
        expect(
          placed[lap]!.msBetween(t.startM, t.endM),
          closeTo(truth(lap, t), 60),
          reason: 'lap $lap turn ${t.number}',
        );
      }
    }
  });

  test('two laps are compared over the same piece of road', () {
    final Map<int, LapTrace> placed = traces(noiseM: 0.5, wide: 4);
    final TurnStretch second = line.turns[1];
    expect(
      turnCostMs(2, line: line, lap: placed[2], other: placed[3]),
      closeTo(truth(2, second) - truth(3, second), 60),
    );
    expect(turnCostMs(2, line: line, lap: placed[2], other: null), isNull);
    expect(turnCostMs(9, line: line, lap: placed[2], other: null), isNull);
  });

  test('a turn costs the usual lap less the quickest, biggest first', () {
    final SessionTurns turns = SessionTurns.of(
      line: line,
      traces: traces(noiseM: 0.5),
      corners: const <ApiLapCorner>[
        ApiLapCorner(
          id: 'c',
          lapId: 'l4',
          sessionId: 'session',
          cornerIndex: 3,
          lapNumber: 4,
          minSpeedMph: 50,
        ),
      ],
    )!;
    expect(turns.isCoarse, isFalse);
    expect(turns.turns.length, 6);

    final TurnLoss worst = turns.costliest.first;
    expect(worst.number, 4);
    expect(worst.quickestLap, 4);
    expect(worst.quickest?.minSpeedMph, 50);
    expect(worst.usual, isNull);
    // 0, .10, .11, .12, .12: the middle one is lap 5's.
    expect(worst.usualLap, 5);
    expect(
      worst.lossMs,
      closeTo(truth(5, worst.stretch) - truth(4, worst.stretch), 40),
    );
  });

  test('a turn is split where the car nears its slowest and leaves it', () {
    final Map<int, LapTrace> placed = traces();
    final TurnStretch fourth = line.turns[3];
    final TurnPasses passes = TurnPasses.of(
      stretch: fourth,
      usual: placed[5]!,
      quickest: placed[4]!,
    )!;
    expect(passes.middleFromM, greaterThan(fourth.startM));
    expect(passes.middleFromM, lessThan(fourth.apexM));
    expect(passes.middleToM, greaterThan(fourth.apexM));
    expect(passes.middleToM, lessThan(fourth.endM));
    // All the speed it gave away was round the slowest point.
    expect(passes.worst, TurnPart.middle);
    expect(
      passes.lost.values.reduce((int a, int b) => a + b),
      closeTo((truth(5, fourth) - truth(4, fourth)) / 10, 4),
    );
  });

  test('a turn with the position lost in it is not split', () {
    final List<StoredSample> samples = circuit.lap(1);
    final double gone = circuit.secondsTo(
      line.turns[2].apexM,
      const <int, double>{},
    );
    samples.removeWhere((StoredSample s) => (s.elapsedS - gone).abs() < 2);
    expect(
      TurnPasses.of(
        stretch: line.turns[2],
        usual: line.trace(samples)!,
        quickest: traces()[4]!,
      ),
      isNull,
    );
  });

  test('both passes brake towards the same point', () {
    ApiLapCorner corner({required double slowestM, double? brakes}) =>
        ApiLapCorner(
          id: 'c',
          lapId: 'l',
          sessionId: 'session',
          cornerIndex: 0,
          lapNumber: 1,
          apexDistanceM: slowestM,
          brakePointM: brakes,
        );
    final ApiLapCorner quickest = corner(slowestM: 500, brakes: 90);
    // Slowest 10 m farther on, but on the brakes in the same place.
    final ApiLapCorner usual = corner(slowestM: 510, brakes: 100);
    expect(brakesBeforeM(quickest, quickest: quickest), 90);
    expect(brakesBeforeM(usual, quickest: quickest), 90);
    expect(brakesBeforeM(corner(slowestM: 510), quickest: quickest), isNull);
  });

  test('the sentence is about where the time went, in driving order', () {
    expect(gainsFor(TurnPart.exit, PassGain.values.toSet()), <PassGain>[
      PassGain.soonerOnPower,
      PassGain.fasterOut,
    ]);
    expect(
      gainsFor(TurnPart.entry, <PassGain>{
        PassGain.fasterMiddle,
        PassGain.brakesLater,
        PassGain.fasterOut,
      }),
      <PassGain>[PassGain.brakesLater, PassGain.fasterMiddle],
    );
    // Braking sooner costs time going in, so it can't be why it was quicker.
    expect(
      gainsFor(TurnPart.entry, <PassGain>{PassGain.brakesEarlier}),
      isEmpty,
    );
  });

  test('two laps are too few to call one of them usual', () {
    final Map<int, LapTrace> placed = traces()
      ..removeWhere((int lap, _) => lap > 2);
    expect(
      SessionTurns.of(
        line: line,
        traces: placed,
        corners: const <ApiLapCorner>[],
      ),
      isNull,
    );
  });

  test('a fix a second is too coarse for a single turn', () {
    expect(
      SessionTurns.of(
        line: line,
        traces: traces(everyS: 1),
        corners: const <ApiLapCorner>[],
      )!.isCoarse,
      isTrue,
    );
  });

  test('where the position was lost there is no time to give', () {
    final List<StoredSample> samples = circuit.lap(1);
    final double at = line.turns[2].startM;
    final double gone = circuit.secondsTo(at, const <int, double>{});
    samples.removeWhere((StoredSample s) => (s.elapsedS - gone).abs() < 2);
    final LapTrace trace = line.trace(samples)!;
    expect(trace.msAt(at), isNull);
    expect(trace.msAt(line.turns[4].startM), isNotNull);
  });

  group('time lost', () {
    final List<double> edges = <double>[
      0,
      line.lengthM * 0.3,
      line.lengthM * 0.7,
      line.lengthM,
    ];

    ApiLapSegment segment(int lap, int index) {
      final Map<int, double> slow = driven[lap]!;
      int msTo(double at) => (circuit.secondsTo(at, slow) * 1000).round();
      final int entry = msTo(edges[index]);
      return ApiLapSegment(
        id: '$lap/$index',
        lapId: 'l$lap',
        sessionId: 'session',
        segmentIndex: index,
        entryOffsetMs: entry,
        durationMs: msTo(edges[index + 1]) - entry,
        lapNumber: lap,
      );
    }

    StoredLap stored(int number, {LapQuality quality = LapQuality.clean}) =>
        StoredLap(
          id: 'l$number',
          sessionId: 'session',
          lapNumber: number,
          quality: quality,
          durationMs: <int>[
            for (int i = 0; i < 3; i++) segment(number, i).durationMs,
          ].reduce((int a, int b) => a + b),
        );

    SessionTimeLost lost({List<ApiLapSegment>? segments}) => SessionTimeLost.of(
      laps: <StoredLap>[
        for (final int lap in driven.keys)
          stored(
            lap,
            quality: lap == 5 ? LapQuality.traffic : LapQuality.clean,
          ),
      ],
      segments: ApiSessionSegments(
        sessionId: 'session',
        segmentCount: 3,
        segments:
            segments ??
            <ApiLapSegment>[
              for (final int lap in driven.keys)
                for (int i = 0; i < 3; i++) segment(lap, i),
            ],
      ),
      line: line,
      traces: traces(noiseM: 0.5),
    )!;

    test('sectors add up, and are placed where Perseus cut them', () {
      final SessionTimeLost all = lost();
      expect(all.laps.length, 5);
      for (int i = 0; i < 3; i++) {
        expect(all.sectors[i].startM, closeTo(edges[i], 3));
        expect(all.sectors[i].endM, closeTo(edges[i + 1], 3));
        // Lap 5 was held up, so it can't hold a best.
        expect(all.sectors[i].lapNumber, isNot(5));
      }
      for (final StoredLap lap in all.laps) {
        expect(
          all.lostMs(lap),
          <int>[
            for (final BestSector s in all.sectors)
              all.sectorMs(lap.lapNumber, s)! - s.bestMs,
          ].reduce((int a, int b) => a + b),
        );
      }
    });

    test('the curve ends on what the lap lost, and is flat on a best', () {
      final SessionTimeLost all = lost();
      for (final StoredLap lap in all.laps) {
        final List<LossPoint> curve = all.curveOf(lap.lapNumber)!;
        expect(curve.first, (atM: 0.0, lostMs: 0.0));
        expect(curve.last.atM, line.lengthM);
        expect(curve.last.lostMs, closeTo(all.lostMs(lap), 0.01));
      }
      final BestSector last = all.sectors.last;
      final List<LossPoint> own = <LossPoint>[
        for (final LossPoint p in all.curveOf(last.lapNumber)!)
          if (p.atM >= last.startM!) p,
      ];
      for (final LossPoint p in own) {
        expect(p.lostMs, closeTo(own.first.lostMs, 0.01));
      }
    });

    test('a lap missing a sector keeps its figures and has no curve', () {
      final SessionTimeLost all = lost(
        segments: <ApiLapSegment>[
          for (final int lap in driven.keys)
            for (int i = 0; i < 3; i++)
              if (lap != 5 || i != 1) segment(lap, i),
        ],
      );
      expect(all.sectorMs(5, all.sectors[1]), isNull);
      expect(all.sectorMs(5, all.sectors[2]), isNotNull);
      expect(all.curveOf(5), isNull);
      expect(all.curveOf(1), isNotNull);
    });

    test('sectors that ran together still add up, and set no best', () {
      // Lap 1 lost the GPS at the first boundary.
      final SessionTimeLost all = lost(
        segments: <ApiLapSegment>[
          for (final int lap in driven.keys)
            for (int i = 0; i < 3; i++)
              if (lap != 1 || i == 2) segment(lap, i),
        ],
      );
      final StoredLap lap = all.laps.first;
      final List<SectorSpan> spans = all.spansOf(lap);
      expect(spans.map((SectorSpan s) => (s.first, s.last)), <(int, int)>[
        (0, 1),
        (2, 2),
      ]);
      expect(
        spans.first.ms,
        segment(1, 0).durationMs + segment(1, 1).durationMs,
      );
      expect(
        spans.fold<int>(
          0,
          (int sum, SectorSpan s) => sum + s.ms! - all.bestMsOf(s),
        ),
        all.lostMs(lap),
      );
      for (final BestSector s in all.sectors.take(2)) {
        expect(s.lapNumber, isNot(1));
      }
    });
  });
}
