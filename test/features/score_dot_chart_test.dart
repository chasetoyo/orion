import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/presentation/widgets/score_dot_chart.dart';

void main() {
  const List<int> season = <int>[
    120_000, 121_000, 119_500, 122_000, 118_000, //
    120_500, 121_500, 119_000, 123_000, 117_000,
  ];

  test('one crawling session does not stretch the scale', () {
    expect(ScoreDotChart.slowestInScale(<int>[...season, 256_000]), 123_000);
  });

  test('an ordinary spread is kept whole', () {
    expect(ScoreDotChart.slowestInScale(season), 123_000);
  });

  test('near-identical laps keep an ordinary slower one', () {
    expect(
      ScoreDotChart.slowestInScale(<int>[
        for (int i = 0; i < 9; i++) 120_000,
        121_000,
      ]),
      121_000,
    );
  });

  test('too few laps to judge are all kept', () {
    expect(
      ScoreDotChart.slowestInScale(<int>[120_000, 121_000, 256_000]),
      256_000,
    );
  });
}
