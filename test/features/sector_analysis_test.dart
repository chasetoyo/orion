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

    test('phases stay exact when a sector edge falls between samples', () {
      // The slow middle pushes both edges off the one-second sample grid.
      final List<StoredSample> uneven = _slowInTheMiddle(
        extraSecondsPerSample: 0.37,
      ).sublist(0, 86);
      for (final SectorPass pass in _measure(uneven)) {
        final int summed = pass.phases.fold(
          0,
          (int total, LapTime phase) => total + phase.milliseconds,
        );
        expect(
          (summed - pass.duration.milliseconds).abs(),
          lessThanOrEqualTo(3),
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

  group('compare', () {
    List<SectorVerdict> compare(List<StoredSample> lap) =>
        SectorAnalysis.compare(
          lap: _measure(lap, lapNumber: 2),
          reference: _measure(_lapSamples()),
        );

    test('a lap against itself is on pace everywhere', () {
      for (final SectorVerdict sector in compare(_lapSamples())) {
        expect(sector.deltaMs, 0);
        expect(sector.focus, isNull);
      }
    });

    test('the biggest loss comes first', () {
      final List<SectorVerdict> verdicts = compare(_slowInTheMiddle());

      expect(verdicts.first.index, 1);
      expect(verdicts.first.deltaMs, greaterThan(SectorVerdict.onPaceMs));
    });

    test('the phase deltas add up to the sector delta', () {
      for (final SectorVerdict sector in compare(_slowInTheMiddle())) {
        final int attributed = sector.phases.fold(
          0,
          (int total, PhaseVerdict p) => total + p.deltaMs,
        );
        // Within rounding: each phase duration is rounded to a millisecond.
        expect((attributed - sector.deltaMs).abs(), lessThanOrEqualTo(3));
      }
    });

    test('the focus is the phase that leaked, with its measurement', () {
      // Slow through the apex only: naming entry or exit would send the driver
      // at the wrong thing.
      final PhaseVerdict focus = compare(_slowInOneCorner()).first.focus!;

      expect(focus.phase, SectorPhase.middle);
      expect(focus.tip, SectorTip.carrySpeedMiddle);
      expect(focus.yours, 30);
      expect(focus.reference, 60);
    });

    test('a sector the reference never drove is dropped, not guessed', () {
      final List<SectorPass> lap = _measure(_lapSamples());
      final List<SectorVerdict> verdicts = SectorAnalysis.compare(
        lap: lap,
        reference: <SectorPass>[lap.first],
      );

      expect(verdicts.single.index, 0);
    });
  });

  group('a tip never contradicts its figures', () {
    for (final (
          SectorPhase phase,
          double yours,
          double reference,
          SectorTip tip,
        )
        in <(SectorPhase, double, double, SectorTip)>[
          (SectorPhase.entry, 0.6, 0.8, SectorTip.brakeHarder),
          (SectorPhase.entry, 0.8, 0.8, SectorTip.brakeLater),
          (SectorPhase.entry, 0.9, 0.8, SectorTip.brakeLater),
          (SectorPhase.entry, 0.5, 0, SectorTip.brakeLess),
          (SectorPhase.entry, 0, 0, SectorTip.carrySpeedIn),
          (SectorPhase.middle, 41, 45, SectorTip.carrySpeedMiddle),
          (SectorPhase.middle, 45, 45, SectorTip.smootherMiddle),
          (SectorPhase.exit, 80, 88, SectorTip.powerSooner),
          (SectorPhase.exit, 88, 88, SectorTip.powerEarlier),
        ]) {
      test('$phase at $yours against $reference', () {
        expect(
          PhaseVerdict(
            phase: phase,
            deltaMs: 200,
            yours: yours,
            reference: reference,
          ).tip,
          tip,
        );
      });
    }
  });
}
