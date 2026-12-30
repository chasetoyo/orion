import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_graph.dart';

void main() {
  test('quicker is higher, and an outlier rests on the foot', () {
    final List<int?> laps = <int?>[
      for (int i = 0; i < 9; i++) 120_000 + i * 100,
      null,
      256_000,
    ];
    final LapGraphScale scale = LapGraphScale.of(laps)!;

    expect(scale.y(120_000, 76), LapGraph.inset);
    expect(scale.y(256_000, 76), 76 - LapGraph.inset);
    // Clear of the outlier, so the two don't read as level.
    expect(scale.y(120_800, 76), lessThan(76 - LapGraph.inset - 5));
  });

  test('a band wider than the laps stays on the graph', () {
    final LapGraphScale scale = LapGraphScale.of(
      <int?>[100, 200],
      bandMs: (50, 300),
    )!;
    expect(scale.y(50, 76), LapGraph.inset);
    expect(scale.y(300, 76), 76 - LapGraph.inset);
  });

  test('identical laps, one lap and no laps all have an answer', () {
    expect(LapGraphScale.of(<int?>[100, 100])!.y(100, 76).isFinite, isTrue);
    expect(LapGraphScale.of(<int?>[100])!.y(100, 76).isFinite, isTrue);
    expect(LapGraphScale.of(<int?>[null]), isNull);
  });
}
