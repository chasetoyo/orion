import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/measurements.dart';

void main() {
  group('Height', () {
    test('the default is 5 feet 10 inches', () {
      const Height height = Height.defaultValue();

      expect(height.feet, 5);
      expect(height.inches, 10);
      expect(height.centimetres, closeTo(177.8, 0.01));
    });

    test('round-trips through feet and inches', () {
      for (int feet = 4; feet <= 7; feet++) {
        for (int inches = 0; inches < 12; inches++) {
          final Height height = Height.fromFeetInches(
            feet: feet,
            inches: inches,
          );
          expect(height.feet, feet, reason: '$feet\' $inches"');
          expect(height.inches, inches, reason: '$feet\' $inches"');
        }
      }
    });

    test('round-trips through whole centimetres', () {
      for (int cm = 140; cm <= 210; cm++) {
        final Height height = Height.fromCentimetres(cm.toDouble());
        expect(height.wholeCentimetres, cm);
      }
    });

    test('rolls up to the next foot rather than reporting 12 inches', () {
      // 5'11.6" — rounding the inches first would otherwise produce 5'12".
      const Height height = Height.fromCentimetres(181.9);

      expect(height.inches, lessThan(12));
      expect(height.feet, 6);
      expect(height.inches, 0);
    });

    test('treats a hundredth of a centimetre as the same height', () {
      expect(
        const Height.fromCentimetres(177.8),
        const Height.fromFeetInches(feet: 5, inches: 10),
      );
    });
  });

  group('Weight', () {
    test('the default is 160 lb', () {
      const Weight weight = Weight.defaultValue();

      expect(weight.wholePounds, 160);
      expect(weight.kilograms, closeTo(72.57, 0.01));
    });

    test('round-trips through whole pounds', () {
      for (int lb = 60; lb <= 450; lb += 7) {
        expect(Weight.fromPounds(lb).wholePounds, lb);
      }
    });

    test('round-trips through whole kilograms', () {
      for (int kg = 25; kg <= 205; kg += 3) {
        expect(Weight.fromKilograms(kg.toDouble()).wholeKilograms, kg);
      }
    });
  });

  group('Speed', () {
    test('converts mph to kph', () {
      const Speed hundred = Speed.fromMph(100);

      expect(hundred.kph, closeTo(160.9344, 0.001));
    });

    test('rounds to whole units either way', () {
      const Speed speed = Speed.fromMph(118.4);

      expect(speed.wholeMph, 118);
      expect(speed.wholeKph, 191);
    });

    test('orders by magnitude', () {
      final List<Speed> speeds = <Speed>[
        const Speed.fromMph(80),
        const Speed.fromMph(20),
        const Speed.fromMph(150),
      ]..sort();

      expect(speeds.map((Speed s) => s.wholeMph), <int>[20, 80, 150]);
    });

    test('treats a hundredth of a mph as the same speed', () {
      expect(const Speed.fromMph(100), const Speed.fromMph(100.001));
    });
  });

  group('MeasurementRanges', () {
    test('offers the right number of days per month', () {
      expect(MeasurementRanges.days(2024, 2).length, 29, reason: 'leap year');
      expect(MeasurementRanges.days(2023, 2).length, 28);
      expect(MeasurementRanges.days(2023, 4).length, 30);
      expect(MeasurementRanges.days(2023, 12).length, 31);
    });

    test('year range spans the accepted ages', () {
      final List<int> years = MeasurementRanges.years(DateTime(2026, 7, 24));

      expect(years.first, 2026 - MeasurementRanges.maxAgeYears);
      expect(years.last, 2026 - MeasurementRanges.minAgeYears);
    });

    test('indexOfNearest finds an exact value', () {
      expect(MeasurementRanges.indexOfNearest(<int>[3, 4, 5, 6, 7], 5), 2);
    });

    test('indexOfNearest clamps a value below the range', () {
      expect(MeasurementRanges.indexOfNearest(<int>[10, 11, 12], 2), 0);
    });

    test('indexOfNearest clamps a value above the range', () {
      expect(MeasurementRanges.indexOfNearest(<int>[10, 11, 12], 99), 2);
    });

    test('indexOfNearest picks the closer of two neighbours', () {
      expect(MeasurementRanges.indexOfNearest(<int>[10, 20, 30], 22), 1);
      expect(MeasurementRanges.indexOfNearest(<int>[10, 20, 30], 28), 2);
    });
  });
}
