import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/presentation/widgets/lane_guide.dart';

void main() {
  test('a scale is ruled at round values inside it', () {
    expect(laneTicks(36, 120, most: 4), <double>[50, 100]);
    expect(laneTicks(-0.6, 0.7, most: 3), <double>[-0.5, 0, 0.5]);
    expect(laneTicks(0, 100, most: 2), <double>[0, 100]);
    // Nothing round fits, so the middle stands in.
    expect(laneTicks(81, 89, most: 2), hasLength(1));
    expect(laneTicks(5, 5, most: 3), <double>[5]);
  });

  test('a turn with no room for its number goes without', () {
    List<(String, double)> labels(List<(int, double)> turns) =>
        turnLabelsAlong(turns, widthOf: (String text) => text.length * 7);
    expect(labels(<(int, double)>[(1, 20), (2, 60)]), <(String, double)>[
      ('1', 20),
      ('2', 60),
    ]);
    expect(
      labels(<(int, double)>[(1, 20), (12, 200), (13, 206), (14, 224)]),
      <(String, double)>[('1', 20), ('12', 200), ('14', 224)],
    );
    expect(labels(const <(int, double)>[]), isEmpty);
  });
}
