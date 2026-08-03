import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/features/sessions/application/sector_analysis.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/stored_session.dart';

/// A straight equator path, one sample per [secondsPerSample], each step the
/// same distance east. Uniform speed by construction, so equal-distance and
/// equal-time division coincide — the base case the other fixtures perturb.
List<StoredSample> _lapSamples({
  int count = 90,
  double secondsPerSample = 1,
  double speedMph = 60,
  double accelX = 0,
  double accelY = 0,
  double latitude = 0,
}) {
  return <StoredSample>[
    for (int i = 0; i <= count; i++)
      StoredSample(
        id: 'sample-$i',
        sessionId: 'session',
        elapsedS: i * secondsPerSample,
        lat: latitude,
        lng: i * 0.0001,
        speedMph: speedMph,
        accelX: accelX,
        accelY: accelY,
      ),
  ];
}

/// The same path, but the middle third is driven slower — the shape of a
/// corner taken badly.
List<StoredSample> _slowInTheMiddle({double extraSecondsPerSample = 0.5}) {
  final List<StoredSample> samples = <StoredSample>[];
  double elapsed = 0;
  for (int i = 0; i <= 90; i++) {
    final bool isMiddle = i >= 30 && i < 60;
    samples.add(
      StoredSample(
        id: 'sample-$i',
        sessionId: 'session',
        elapsedS: elapsed,
        lat: 0,
        lng: i * 0.0001,
        speedMph: isMiddle ? 30 : 60,
      ),
    );
    elapsed += isMiddle ? 1 + extraSecondsPerSample : 1;
  }
  return samples;
}

/// Slow only through the middle third of the *middle sector* — one corner
/// taken badly, rather than a whole sector driven badly. Sector 2 spans
/// samples 30–60, so its cornering phase is 40–50.
List<StoredSample> _slowInOneCorner() {
  final List<StoredSample> samples = <StoredSample>[];
  double elapsed = 0;
  for (int i = 0; i <= 90; i++) {
    final bool isApex = i >= 40 && i < 50;
    samples.add(
      StoredSample(
        id: 'sample-$i',
        sessionId: 'session',
        elapsedS: elapsed,
        lat: 0,
        lng: i * 0.0001,
        speedMph: isApex ? 30 : 60,
      ),
    );
    elapsed += isApex ? 1.5 : 1;
  }
  return samples;
}

List<SectorPass> _measure(List<StoredSample> samples, {int lapNumber = 1}) {
  return SectorAnalysis.measureLap(
    samples: samples,
    splitLines: const <GeoSegment>[],
    lapNumber: lapNumber,
  );
}

void main() {
  group('measureLap', () {
    test('a lap too short to divide measures nothing', () {
      expect(_measure(<StoredSample>[]), isEmpty);
      expect(
        _measure(<StoredSample>[
          const StoredSample(
            id: 'a',
            sessionId: 's',
            elapsedS: 0,
            lat: 0,
            lng: 0,
          ),
        ]),
        isEmpty,
      );
    });

    test('falls back to three sectors without split lines', () {
      expect(_measure(_lapSamples()).length, 3);
    });

    test('phase durations sum to the sector they came from', () {
      // The attribution has to be exact, or the per-factor deltas shown to a
      // driver would not add up to the sector delta shown above them.
      for (final SectorPass pass in _measure(_lapSamples())) {
        final int summed = pass.phases.fold(
          0,
          (int total, LapTime phase) => total + phase.milliseconds,
        );
        expect(
          (summed - pass.duration.milliseconds).abs(),
          lessThanOrEqualTo(2),
        );
      }
    });

    test('deceleration is reported positive and coasting is not braking', () {
      // -0.4G is braking; the threshold exists so a slight downhill or a lift
      // is not reported as a brake application that never happened.
      expect(_measure(_lapSamples(accelX: -0.4)).first.peakDecelG, 0.4);
      expect(_measure(_lapSamples(accelX: -0.05)).first.peakDecelG, 0);
    });

    test('measures the slowest point, not the average', () {
      final SectorPass middle = _measure(_slowInTheMiddle())[1];
      expect(middle.minSpeedMph, 30);
    });
  });

  group('bestPassPerSector', () {
    test('takes each sector from whichever lap owned it', () {
      final List<SectorPass> quickStart = _measure(_lapSamples());
      final List<SectorPass> quickMiddle = _measure(
        _slowInTheMiddle(extraSecondsPerSample: -0.3),
        lapNumber: 2,
      );

      final List<SectorPass> best = SectorAnalysis.bestPassPerSector(
        <List<SectorPass>>[quickStart, quickMiddle],
      );

      // The theoretical best is the point: no single lap has to have strung
      // these together for each of them to have been driven.
      expect(best.length, 3);
      expect(best[1].lapNumber, 2);
    });
  });

  group('score', () {
    test('matching the reference scores ten across the phases', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final List<SectorVerdict> verdicts = SectorAnalysis.score(
        lap: lap,
        reference: lap,
        allLaps: <List<SectorPass>>[lap],
      );

      for (final SectorVerdict sector in verdicts) {
        for (final SectorFactorScore factor in sector.factors) {
          if (factor.hasDelta) expect(factor.score, 10);
        }
        expect(sector.deltaMs, 0);
      }
    });

    test('a slower phase loses its score and owns the delta', () {
      final List<SectorPass> reference = _measure(_lapSamples());
      final List<SectorPass> slow = _measure(_slowInTheMiddle(), lapNumber: 2);

      final SectorVerdict middle = SectorAnalysis.score(
        lap: slow,
        reference: reference,
        allLaps: <List<SectorPass>>[reference, slow],
      )[1];

      expect(middle.deltaMs, greaterThan(0));
      final SectorFactorScore cornering = middle.factors.firstWhere(
        (SectorFactorScore f) => f.factor == SectorFactor.cornering,
      );
      expect(cornering.score, lessThan(10));
      // The measurement is the explanation: 30 mph against the reference's 60.
      expect(cornering.yours, 30);
      expect(cornering.reference, 60);
    });

    test('the phase deltas add up to the sector delta', () {
      final List<SectorPass> reference = _measure(_lapSamples());
      final List<SectorPass> slow = _measure(_slowInTheMiddle(), lapNumber: 2);

      for (final SectorVerdict sector in SectorAnalysis.score(
        lap: slow,
        reference: reference,
        allLaps: <List<SectorPass>>[reference, slow],
      )) {
        final int attributed = sector.factors
            .where((SectorFactorScore f) => f.hasDelta)
            .fold(0, (int total, SectorFactorScore f) => total + f.deltaMs);
        // Within rounding: each phase duration is rounded to a millisecond.
        expect((attributed - sector.deltaMs).abs(), lessThanOrEqualTo(3));
      }
    });

    test('consistency and line never claim a share of the time', () {
      // Otherwise the factor deltas would double-count against the sector's.
      final List<SectorPass> lap = _measure(_lapSamples());
      final SectorVerdict sector = SectorAnalysis.score(
        lap: lap,
        reference: lap,
        allLaps: <List<SectorPass>>[lap],
      ).first;

      for (final SectorFactorScore factor in sector.factors) {
        if (factor.factor == SectorFactor.consistency ||
            factor.factor == SectorFactor.line) {
          expect(factor.hasDelta, isFalse);
          expect(factor.deltaMs, 0);
        }
      }
    });

    test('a single lap reads as a neutral consistency, not a perfect one', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final SectorFactorScore consistency =
          SectorAnalysis.score(
            lap: lap,
            reference: lap,
            allLaps: <List<SectorPass>>[lap],
          ).first.factors.firstWhere(
            (SectorFactorScore f) => f.factor == SectorFactor.consistency,
          );

      // One lap is trivially consistent with itself, which says nothing about
      // the driver.
      expect(consistency.score, 5);
    });

    test('an identical line scores ten, a parallel one scores lower', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final List<SectorPass> offset = _measure(
        // ~2.2m north of the reference the whole way round.
        _lapSamples(latitude: 0.00002),
        lapNumber: 2,
      );

      double lineScore(List<SectorPass> pass, List<SectorPass> against) {
        return SectorAnalysis.score(
              lap: pass,
              reference: against,
              allLaps: <List<SectorPass>>[against, pass],
            ).first.factors
            .firstWhere((SectorFactorScore f) => f.factor == SectorFactor.line)
            .score;
      }

      expect(lineScore(lap, lap), 10);
      expect(lineScore(offset, lap), lessThan(10));
    });

    test('a sector the reference never drove is dropped, not guessed', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final List<SectorVerdict> verdicts = SectorAnalysis.score(
        lap: lap,
        reference: <SectorPass>[lap.first],
        allLaps: <List<SectorPass>>[lap],
      );

      expect(verdicts.length, 1);
      expect(verdicts.first.index, 0);
    });
  });

  group('what to improve', () {
    test('the weakest factor is the phase that actually leaked', () {
      // Slow through the apex only — braking and exit matched the reference,
      // so naming either of those would send the driver at the wrong thing.
      final List<SectorPass> reference = _measure(_lapSamples());
      final List<SectorPass> slow = _measure(_slowInOneCorner(), lapNumber: 2);

      final SectorVerdict middle = SectorAnalysis.score(
        lap: slow,
        reference: reference,
        allLaps: <List<SectorPass>>[reference, slow],
      )[1];

      expect(middle.weakest?.factor, SectorFactor.cornering);
    });

    test('a sector slow everywhere does not single one phase out wrongly', () {
      // Every phase lost the same time, so whichever is named, the delta on
      // it has to be real rather than a tie-break artefact.
      final List<SectorPass> reference = _measure(_lapSamples());
      final List<SectorPass> slow = _measure(_slowInTheMiddle(), lapNumber: 2);

      final SectorVerdict middle = SectorAnalysis.score(
        lap: slow,
        reference: reference,
        allLaps: <List<SectorPass>>[reference, slow],
      )[1];

      expect(middle.weakest?.hasDelta, isTrue);
      expect(middle.weakest!.deltaMs, greaterThan(0));
    });

    test('a sector at or under the reference still names its weakest', () {
      // With nothing lost there is no "fix this", but the screen still has to
      // show something rather than a blank row.
      final List<SectorPass> lap = _measure(_lapSamples());
      final SectorVerdict sector = SectorAnalysis.score(
        lap: lap,
        reference: lap,
        allLaps: <List<SectorPass>>[lap],
      ).first;

      expect(sector.weakest, isNotNull);
    });

    test('the worst sector is the one to work on first', () {
      final List<SectorPass> reference = _measure(_lapSamples());
      final List<SectorPass> slow = _measure(_slowInTheMiddle(), lapNumber: 2);

      final SessionAnalysis analysis = SessionAnalysis(
        sectors: SectorAnalysis.score(
          lap: slow,
          reference: reference,
          allLaps: <List<SectorPass>>[reference, slow],
        ),
        lapNumber: 2,
        referenceLapNumber: 1,
        isDerivedSectors: true,
      );

      expect(analysis.worstSector?.index, 1);
      expect(analysis.deltaMs, greaterThan(0));
    });

    test('nothing is worst when every sector matched', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final SessionAnalysis analysis = SessionAnalysis(
        sectors: SectorAnalysis.score(
          lap: lap,
          reference: lap,
          allLaps: <List<SectorPass>>[lap],
        ),
        lapNumber: 1,
        referenceLapNumber: null,
        isDerivedSectors: true,
      );

      expect(analysis.worstSector, isNull);
    });
  });
}
