import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/lap_scale.dart';

void main() {
  const List<int> season = <int>[
    120_000, 121_000, 119_500, 122_000, 118_000, //
    120_500, 121_500, 119_000, 123_000, 117_000,
  ];

  test('one crawling session does not stretch the scale', () {
    expect(slowestInScale(<int>[...season, 256_000]), 123_000);
  });

  test('an ordinary spread is kept whole', () {
    expect(slowestInScale(season), 123_000);
  });

  test('near-identical laps keep an ordinary slower one', () {
    expect(
      slowestInScale(<int>[for (int i = 0; i < 9; i++) 120_000, 121_000]),
      121_000,
    );
  });

  test('too few laps to judge are all kept', () {
    expect(slowestInScale(<int>[120_000, 121_000, 256_000]), 256_000);
  });
}
