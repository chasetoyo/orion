import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/core/units/measurement_labels.dart';

void main() {
  group('LapTime', () {
    test('splits milliseconds into minutes, seconds and thousandths', () {
      const LapTime time = LapTime.fromMilliseconds(88412); // 1:28.412

      expect(time.minutes, 1);
      expect(time.seconds, 28);
      expect(time.thousandths, 412);
    });

    test('is under a minute only below 60,000ms', () {
      expect(const LapTime.fromMilliseconds(59999).isUnderMinute, isTrue);
      expect(const LapTime.fromMilliseconds(60000).isUnderMinute, isFalse);
    });

    test('orders by magnitude', () {
      final List<LapTime> times = <LapTime>[
        const LapTime.fromMilliseconds(88412),
        const LapTime.fromMilliseconds(45231),
        const LapTime.fromMilliseconds(90000),
      ]..sort();

      expect(times.map((LapTime t) => t.milliseconds), <int>[
        45231,
        88412,
        90000,
      ]);
    });

    test('has value equality', () {
      expect(
        const LapTime.fromMilliseconds(88412),
        const LapTime.fromMilliseconds(88412),
      );
      expect(
        const LapTime.fromMilliseconds(88412) ==
            const LapTime.fromMilliseconds(88413),
        isFalse,
      );
    });

    test('differenceTo is signed milliseconds, not absolute', () {
      const LapTime slower = LapTime.fromMilliseconds(88412);
      const LapTime faster = LapTime.fromMilliseconds(87000);

      expect(slower.differenceTo(faster), 1412);
      expect(faster.differenceTo(slower), -1412);
    });

    test('zero is the additive identity for comparison', () {
      expect(const LapTime.zero().milliseconds, 0);
    });
  });

  test('LapTimeLabels.tenthsLabel reads to the tenth', () {
    expect(const LapTime.fromMilliseconds(88400).tenthsLabel, '1:28.4');
    expect(const LapTime.fromMilliseconds(65000).tenthsLabel, '1:05.0');
    expect(const LapTime.fromMilliseconds(45200).tenthsLabel, '45.2');
  });

  group('LapTimeLabels.label', () {
    test('formats a lap over a minute as m:ss.SSS', () {
      expect(const LapTime.fromMilliseconds(88412).label, '1:28.412');
    });

    test('drops the minute under 60 seconds', () {
      expect(const LapTime.fromMilliseconds(45231).label, '45.231');
    });

    test('pads thousandths and seconds with leading zeros above a minute', () {
      // 1 minute, 2 seconds, 5 thousandths.
      expect(const LapTime.fromMilliseconds(62005).label, '1:02.005');
    });

    test('does not pad seconds under a minute', () {
      expect(const LapTime.fromMilliseconds(5231).label, '5.231');
    });

    test('handles ten-minute-plus times', () {
      // 12 minutes, 3 seconds, 400 thousandths.
      expect(const LapTime.fromMilliseconds(723400).label, '12:03.400');
    });

    test('exact seconds still show three decimal places', () {
      expect(const LapTime.fromMilliseconds(30000).label, '30.000');
    });
  });

  group('LapTimeLabels.shortLabel', () {
    test('drops the thousandths, keeping the rest of the shape', () {
      expect(const LapTime.fromMilliseconds(88412).shortLabel, '1:28.41');
      expect(const LapTime.fromMilliseconds(62005).shortLabel, '1:02.00');
      expect(const LapTime.fromMilliseconds(5231).shortLabel, '5.23');
    });

    test('truncates rather than rounding', () {
      // 45.999 must never read as 46.00: the lap has not been run yet.
      expect(const LapTime.fromMilliseconds(45999).shortLabel, '45.99');
    });
  });

  group('LapTimeLabels.clockLabel', () {
    test('elapsed minutes and seconds, no fractions', () {
      expect(const LapTime.fromMilliseconds(724900).clockLabel, '12:04');
    });

    test('picks up an hours field once past one', () {
      expect(const LapTime.fromMilliseconds(3922000).clockLabel, '1:05:22');
    });
  });

  group('LapTimeLabels.deltaLabel', () {
    test('a slower time is a positive delta', () {
      const LapTime lap = LapTime.fromMilliseconds(88412);
      const LapTime best = LapTime.fromMilliseconds(87000);

      expect(lap.deltaLabel(best), '+1.41');
    });

    test('a faster time is a negative delta with the minus sign', () {
      const LapTime lap = LapTime.fromMilliseconds(87000);
      const LapTime best = LapTime.fromMilliseconds(88412);

      expect(lap.deltaLabel(best), '−1.41');
    });

    test('a dead-even time is signed zero, not blank', () {
      const LapTime lap = LapTime.fromMilliseconds(88412);

      expect(lap.deltaLabel(lap), '+0.00');
    });

    test('rounds to two decimal places', () {
      const LapTime lap = LapTime.fromMilliseconds(88416);
      const LapTime best = LapTime.fromMilliseconds(88412);

      // 4ms difference rounds to 0.00, not truncates to something else.
      expect(lap.deltaLabel(best), '+0.00');
    });
  });
}
