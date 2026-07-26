import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/lap_time.dart';
import 'package:raceline/features/sessions/application/lap_analysis.dart';
import 'package:raceline/services/api/models/track_geometry.dart';
import 'package:raceline/services/database/stored_session.dart';

/// A straight path along the equator, `count + 1` samples, one per second,
/// each [stepDegreesLongitude] further east than the last. Uniform speed by
/// construction, so distance-based and time-based division coincide — the
/// base case every other synthetic fixture perturbs.
List<StoredSample> _straightSamples({
  required int count,
  double stepDegreesLongitude = 0.0001, // ~11.1m at the equator
  double startLongitude = 0,
  double startElapsedS = 0,
}) {
  return <StoredSample>[
    for (int i = 0; i <= count; i++)
      StoredSample(
        id: 'sample-$i',
        sessionId: 'session',
        elapsedS: startElapsedS + i,
        lat: 0,
        lng: startLongitude + i * stepDegreesLongitude,
      ),
  ];
}

StoredLap _lap({required int lapNumber, int? durationMs, String id = 'lap'}) {
  return StoredLap(
    id: id,
    sessionId: 'session',
    lapNumber: lapNumber,
    durationMs: durationMs,
  );
}

/// A perpendicular split line crossing the equator path at [longitude].
GeoSegment _splitLineAt(double longitude) {
  return GeoSegment(
    a: GeoPoint(latitude: -0.001, longitude: longitude),
    b: GeoPoint(latitude: 0.001, longitude: longitude),
  );
}

void main() {
  group('LapAnalysis.miniSectorsFor', () {
    test('divides a uniform-speed lap into equal-time mini-sectors', () {
      final List<StoredSample> samples = _straightSamples(count: 20);

      final List<MiniSector> sectors = LapAnalysis.miniSectorsFor(samples);

      expect(sectors, hasLength(LapAnalysis.miniSectorDivisions));
      for (final MiniSector sector in sectors) {
        expect(sector.duration.milliseconds, closeTo(1000, 5));
      }
    });

    test('is empty for fewer than two samples', () {
      expect(LapAnalysis.miniSectorsFor(const <StoredSample>[]), isEmpty);
      expect(LapAnalysis.miniSectorsFor(_straightSamples(count: 0)), isEmpty);
    });

    test('divides by distance, not time', () {
      // First half covers far more ground per second than the second half —
      // a driver flat out on a straight, then crawling through a hairpin.
      final List<StoredSample> fast = _straightSamples(
        count: 10,
        stepDegreesLongitude: 0.001,
      );
      final List<StoredSample> slow = _straightSamples(
        count: 10,
        stepDegreesLongitude: 0.00001,
        startLongitude: fast.last.lng,
        startElapsedS: fast.last.elapsedS,
      );
      final List<StoredSample> samples = <StoredSample>[
        ...fast,
        ...slow.skip(1), // skip the shared boundary sample
      ];

      final List<MiniSector> sectors = LapAnalysis.miniSectorsFor(samples);

      // Equal-time division would put the 50%-distance boundary at exactly
      // 10s (halfway through 20 samples of 1s each). Because the fast half
      // covers almost all the distance, the true 50%-distance mark falls
      // well before that.
      final double halfwayTime = sectors
          .take(LapAnalysis.miniSectorDivisions ~/ 2)
          .fold(
            0.0,
            (double sum, MiniSector s) => sum + s.duration.milliseconds,
          )
          .toDouble();
      expect(halfwayTime, lessThan(10000));
    });

    test('a lap with no distance does not divide by zero', () {
      final List<StoredSample> stationary = <StoredSample>[
        StoredSample(id: 'a', sessionId: 's', elapsedS: 0, lat: 0, lng: 0),
        StoredSample(id: 'b', sessionId: 's', elapsedS: 5, lat: 0, lng: 0),
      ];

      final List<MiniSector> sectors = LapAnalysis.miniSectorsFor(stationary);

      expect(sectors, hasLength(LapAnalysis.miniSectorDivisions));
      expect(
        sectors.every((MiniSector s) => s.duration.milliseconds == 0),
        isTrue,
      );
    });
  });

  group('LapAnalysis.bestMiniSectorTimes', () {
    /// A full-length (real `miniSectorsFor` output is always exactly
    /// [LapAnalysis.miniSectorDivisions] long, or empty) lap where every
    /// mini-sector takes [baseMs], except for two indices set explicitly —
    /// so a test only has to reason about the indices it cares about.
    List<MiniSector> lapWith(
      int baseMs, {
      Map<int, int> overrides = const <int, int>{},
    }) {
      return List<MiniSector>.generate(
        LapAnalysis.miniSectorDivisions,
        (int i) => MiniSector(
          index: i,
          duration: LapTime.fromMilliseconds(overrides[i] ?? baseMs),
        ),
      );
    }

    test('takes the fastest recorded time at each index', () {
      final List<MiniSector> lapA = lapWith(
        1000,
        overrides: <int, int>{0: 900, 1: 1200},
      );
      final List<MiniSector> lapB = lapWith(
        1000,
        overrides: <int, int>{0: 1100, 1: 1000},
      );

      final List<LapTime> best = LapAnalysis.bestMiniSectorTimes(
        <List<MiniSector>>[lapA, lapB],
      );

      expect(best[0].milliseconds, 900);
      expect(best[1].milliseconds, 1000);
      expect(
        best[2].milliseconds,
        1000,
        reason: 'unchanged indices still compare',
      );
    });

    test('skips laps whose mini-sector count does not match', () {
      final List<MiniSector> full = List<MiniSector>.generate(
        LapAnalysis.miniSectorDivisions,
        (int i) => MiniSector(
          index: i,
          duration: const LapTime.fromMilliseconds(1000),
        ),
      );
      const List<MiniSector> short = <MiniSector>[
        MiniSector(index: 0, duration: LapTime.fromMilliseconds(1)),
      ];

      final List<LapTime> best = LapAnalysis.bestMiniSectorTimes(
        <List<MiniSector>>[full, short],
      );

      expect(best, hasLength(LapAnalysis.miniSectorDivisions));
      expect(best.first.milliseconds, 1000);
    });

    test('is empty with no comparable laps', () {
      expect(
        LapAnalysis.bestMiniSectorTimes(const <List<MiniSector>>[]),
        isEmpty,
      );
    });
  });

  group('LapAnalysis.sectorTimesFor', () {
    test('splits at each split-line crossing, in order', () {
      final List<StoredSample> samples = _straightSamples(count: 20);
      final List<GeoSegment> splitLines = <GeoSegment>[
        _splitLineAt(0.00145), // crosses second, but listed first
        _splitLineAt(0.00045), // crosses first
      ];

      final List<LapTime> sectors = LapAnalysis.sectorTimesFor(
        samples: samples,
        splitLines: splitLines,
      );

      expect(sectors, hasLength(3));
      expect(sectors[0].milliseconds, closeTo(4500, 5));
      expect(sectors[1].milliseconds, closeTo(10000, 5));
      expect(sectors[2].milliseconds, closeTo(5500, 5));
      // The three sectors still sum to the whole lap.
      final int total = sectors.fold(
        0,
        (int sum, LapTime t) => sum + t.milliseconds,
      );
      expect(total, closeTo(20000, 10));
    });

    test('falls back to distance thirds when a line is never crossed', () {
      final List<StoredSample> samples = _straightSamples(count: 20);
      final List<GeoSegment> splitLines = <GeoSegment>[
        _splitLineAt(0.00045), // crosses
        _splitLineAt(5.0), // nowhere near the recorded path
      ];

      final List<LapTime> sectors = LapAnalysis.sectorTimesFor(
        samples: samples,
        splitLines: splitLines,
      );

      // Not the 2-sector split the (incomplete) crossing set would imply —
      // three roughly-equal thirds instead.
      expect(sectors, hasLength(3));
      for (final LapTime sector in sectors) {
        expect(sector.milliseconds, closeTo(20000 / 3, 50));
      }
    });

    test('falls back to distance thirds with no split lines at all', () {
      final List<StoredSample> samples = _straightSamples(count: 20);

      final List<LapTime> sectors = LapAnalysis.sectorTimesFor(
        samples: samples,
        splitLines: const <GeoSegment>[],
      );

      expect(sectors, hasLength(3));
    });

    test('uses the first crossing when a path crosses a line twice', () {
      // Out along the path, then straight back — a driver doubling back over
      // the same split, which a naive "last match wins" scan would get wrong.
      final List<StoredSample> out = _straightSamples(count: 10);
      final List<StoredSample> back = <StoredSample>[
        for (int i = 1; i <= 10; i++)
          StoredSample(
            id: 'back-$i',
            sessionId: 'session',
            elapsedS: 10.0 + i,
            lat: 0,
            lng: out.last.lng - i * 0.0001,
          ),
      ];
      final List<StoredSample> samples = <StoredSample>[...out, ...back];
      // Crosses at ~4.5s outbound and ~15.5s on the way back.
      final List<GeoSegment> splitLines = <GeoSegment>[_splitLineAt(0.00045)];

      final List<LapTime> sectors = LapAnalysis.sectorTimesFor(
        samples: samples,
        splitLines: splitLines,
      );

      expect(sectors, hasLength(2));
      expect(sectors[0].milliseconds, closeTo(4500, 5));
      expect(sectors[1].milliseconds, closeTo(15500, 5));
    });

    test('is empty for fewer than two samples', () {
      expect(
        LapAnalysis.sectorTimesFor(
          samples: const <StoredSample>[],
          splitLines: const <GeoSegment>[],
        ),
        isEmpty,
      );
    });
  });

  group('LapAnalysis.optimalLap', () {
    test('sums the fastest sector from each lap', () {
      const List<LapTime> lapA = <LapTime>[
        LapTime.fromMilliseconds(30000),
        LapTime.fromMilliseconds(32000),
        LapTime.fromMilliseconds(29000),
      ];
      const List<LapTime> lapB = <LapTime>[
        LapTime.fromMilliseconds(31000),
        LapTime.fromMilliseconds(30000),
        LapTime.fromMilliseconds(31000),
      ];

      final LapTime? optimal = LapAnalysis.optimalLap(<List<LapTime>>[
        lapA,
        lapB,
      ]);

      expect(optimal!.milliseconds, 30000 + 30000 + 29000);
    });

    test('is hidden — null — with fewer than two comparable laps', () {
      const List<LapTime> lapA = <LapTime>[LapTime.fromMilliseconds(30000)];

      expect(LapAnalysis.optimalLap(<List<LapTime>>[lapA]), isNull);
      expect(LapAnalysis.optimalLap(const <List<LapTime>>[]), isNull);
    });

    test('is null when laps disagree on sector count', () {
      const List<LapTime> threeSectors = <LapTime>[
        LapTime.fromMilliseconds(10000),
        LapTime.fromMilliseconds(10000),
        LapTime.fromMilliseconds(10000),
      ];
      const List<LapTime> twoSectors = <LapTime>[
        LapTime.fromMilliseconds(15000),
        LapTime.fromMilliseconds(15000),
      ];

      expect(
        LapAnalysis.optimalLap(<List<LapTime>>[threeSectors, twoSectors]),
        isNull,
      );
    });

    test('ignores laps with no sector data of their own', () {
      const List<LapTime> lapA = <LapTime>[
        LapTime.fromMilliseconds(30000),
        LapTime.fromMilliseconds(30000),
      ];
      const List<LapTime> lapB = <LapTime>[
        LapTime.fromMilliseconds(29000),
        LapTime.fromMilliseconds(31000),
      ];

      final LapTime? optimal = LapAnalysis.optimalLap(<List<LapTime>>[
        lapA,
        const <LapTime>[], // e.g. a lap whose samples never loaded
        lapB,
      ]);

      expect(optimal!.milliseconds, 29000 + 30000);
    });
  });

  group('LapAnalysis.miniSectorTones', () {
    /// A full-length lap where every mini-sector takes [baseMs], except for
    /// indices set explicitly.
    List<MiniSector> lapWith(
      int baseMs, {
      Map<int, int> overrides = const <int, int>{},
    }) {
      return List<MiniSector>.generate(
        LapAnalysis.miniSectorDivisions,
        (int i) => MiniSector(
          index: i,
          duration: LapTime.fromMilliseconds(overrides[i] ?? baseMs),
        ),
      );
    }

    test('is neutral everywhere with no other laps to compare against', () {
      final List<MiniSectorTone> tones = LapAnalysis.miniSectorTones(
        current: lapWith(1000),
        otherLaps: const <List<MiniSector>>[],
      );

      expect(tones, hasLength(LapAnalysis.miniSectorDivisions));
      expect(
        tones.every((MiniSectorTone t) => t == MiniSectorTone.neutral),
        isTrue,
      );
    });

    test('reads faster, slower, and best against the fastest other lap', () {
      final List<MiniSector> current = lapWith(
        1000,
        overrides: <int, int>{0: 800, 1: 1200, 2: 1000},
      );
      final List<MiniSector> other = lapWith(1000);

      final List<MiniSectorTone> tones = LapAnalysis.miniSectorTones(
        current: current,
        otherLaps: <List<MiniSector>>[other],
      );

      expect(tones[0], MiniSectorTone.best); // beats the only other lap
      expect(tones[1], MiniSectorTone.slower);
      expect(tones[2], MiniSectorTone.best); // tied — still the session best
    });

    test('a tiny difference reads as neutral, not a false green or red', () {
      final List<MiniSector> current = lapWith(
        1000,
        overrides: <int, int>{0: 1002},
      );
      final List<MiniSector> other = lapWith(1000);

      final List<MiniSectorTone> tones = LapAnalysis.miniSectorTones(
        current: current,
        otherLaps: <List<MiniSector>>[other],
      );

      expect(tones[0], MiniSectorTone.neutral);
    });

    test('is empty for a lap too short to divide', () {
      expect(
        LapAnalysis.miniSectorTones(
          current: const <MiniSector>[],
          otherLaps: const <List<MiniSector>>[],
        ),
        isEmpty,
      );
    });
  });

  group('LapAnalysis.cumulativeDeltaMs', () {
    List<MiniSector> lapWith(
      int baseMs, {
      Map<int, int> overrides = const <int, int>{},
    }) {
      return List<MiniSector>.generate(
        LapAnalysis.miniSectorDivisions,
        (int i) => MiniSector(
          index: i,
          duration: LapTime.fromMilliseconds(overrides[i] ?? baseMs),
        ),
      );
    }

    test('accumulates the gap against the best other lap', () {
      final List<MiniSector> current = lapWith(
        1000,
        overrides: <int, int>{0: 1100, 1: 900},
      );
      final List<MiniSector> other = lapWith(1000);

      final List<int> deltas = LapAnalysis.cumulativeDeltaMs(
        current: current,
        otherLaps: <List<MiniSector>>[other],
      );

      expect(deltas, hasLength(LapAnalysis.miniSectorDivisions));
      expect(deltas[0], 100); // 100ms behind
      expect(deltas[1], 0); // clawed the 100ms back
      expect(deltas[2], 0); // unchanged thereafter
    });

    test('is empty with no other laps to compare against', () {
      expect(
        LapAnalysis.cumulativeDeltaMs(
          current: lapWith(1000),
          otherLaps: const <List<MiniSector>>[],
        ),
        isEmpty,
      );
    });
  });

  group('LapAnalysis.miniSectorBoundaryTimes', () {
    test('has one more entry than there are divisions', () {
      final List<double> boundaries = LapAnalysis.miniSectorBoundaryTimes(
        _straightSamples(count: 20),
      );

      expect(boundaries, hasLength(LapAnalysis.miniSectorDivisions + 1));
      expect(boundaries.first, 0);
      expect(boundaries.last, 20);
    });

    test('is empty for fewer than two samples', () {
      expect(
        LapAnalysis.miniSectorBoundaryTimes(const <StoredSample>[]),
        isEmpty,
      );
    });
  });

  group('LapAnalysis.miniSectorIndexForSamples', () {
    test('buckets samples in non-decreasing order across the full range', () {
      final List<StoredSample> samples = _straightSamples(count: 20);

      final List<int> buckets = LapAnalysis.miniSectorIndexForSamples(samples);

      expect(buckets, hasLength(samples.length));
      expect(buckets.first, 0);
      expect(buckets.last, LapAnalysis.miniSectorDivisions - 1);
      for (int i = 1; i < buckets.length; i++) {
        expect(buckets[i], greaterThanOrEqualTo(buckets[i - 1]));
      }
    });

    test('a lap with no distance buckets every sample at zero', () {
      final List<StoredSample> stationary = <StoredSample>[
        StoredSample(id: 'a', sessionId: 's', elapsedS: 0, lat: 0, lng: 0),
        StoredSample(id: 'b', sessionId: 's', elapsedS: 5, lat: 0, lng: 0),
      ];

      expect(LapAnalysis.miniSectorIndexForSamples(stationary), <int>[0, 0]);
    });
  });

  group('LapAnalysis.bracketFor', () {
    const List<double> times = <double>[0, 1, 2, 3, 4];

    test('interpolates between the two straddling entries', () {
      final (int index, double fraction) = LapAnalysis.bracketFor(times, 2.25);

      expect(index, 2);
      expect(fraction, closeTo(0.25, 1e-9));
    });

    test('clamps at or before the first entry', () {
      expect(LapAnalysis.bracketFor(times, -5), (0, 0.0));
      expect(LapAnalysis.bracketFor(times, 0), (0, 0.0));
    });

    test('clamps at or after the last entry', () {
      expect(LapAnalysis.bracketFor(times, 99), (3, 1.0));
      expect(LapAnalysis.bracketFor(times, 4), (3, 1.0));
    });
  });

  group('LapAnalysis.bestAndWorstLap', () {
    test('picks the fastest and slowest completed racing laps', () {
      final List<StoredLap> laps = <StoredLap>[
        _lap(lapNumber: 1, durationMs: 90000, id: 'lap-1'),
        _lap(lapNumber: 2, durationMs: 88412, id: 'lap-2'),
        _lap(lapNumber: 3, durationMs: 95000, id: 'lap-3'),
      ];

      final BestAndWorstLap result = LapAnalysis.bestAndWorstLap(laps);

      expect(result.best!.id, 'lap-2');
      expect(result.worst!.id, 'lap-3');
    });

    test('excludes the out-lap even when it would otherwise be fastest', () {
      final List<StoredLap> laps = <StoredLap>[
        _lap(lapNumber: 0, durationMs: 1, id: 'out-lap'),
        _lap(lapNumber: 1, durationMs: 90000, id: 'lap-1'),
      ];

      final BestAndWorstLap result = LapAnalysis.bestAndWorstLap(laps);

      expect(result.best!.id, 'lap-1');
      expect(result.worst!.id, 'lap-1');
    });

    test('excludes unclosed laps', () {
      final List<StoredLap> laps = <StoredLap>[
        _lap(lapNumber: 1, durationMs: 90000, id: 'lap-1'),
        _lap(lapNumber: 2, id: 'in-progress'), // no durationMs
      ];

      final BestAndWorstLap result = LapAnalysis.bestAndWorstLap(laps);

      expect(result.best!.id, 'lap-1');
      expect(result.worst!.id, 'lap-1');
    });

    test('both null with no completed racing laps', () {
      final BestAndWorstLap empty = LapAnalysis.bestAndWorstLap(
        const <StoredLap>[],
      );
      expect(empty.best, isNull);
      expect(empty.worst, isNull);

      final BestAndWorstLap onlyOutLap = LapAnalysis.bestAndWorstLap(
        <StoredLap>[_lap(lapNumber: 0, durationMs: 40000)],
      );
      expect(onlyOutLap.best, isNull);
      expect(onlyOutLap.worst, isNull);
    });
  });
}
