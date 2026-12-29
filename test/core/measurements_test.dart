import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/measurements.dart';

void main() {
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
