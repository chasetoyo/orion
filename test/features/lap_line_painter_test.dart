import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/lap_analysis.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_line_painter.dart';

Widget _lap({required bool closed, double? maxGapS, double width = 200}) {
  return Center(
    child: SizedBox(
      width: width,
      height: 200,
      child: CustomPaint(
        painter: LapLinePainter(
          points: const <Offset>[Offset(0, 0), Offset(1, 0), Offset(1, 1)],
          relativeElapsedS: const <double>[0, 1, 2],
          miniSectorIndexForPoint: const <int>[0, 0, 0],
          tones: const <MiniSectorTone>[],
          liveElapsedS: 0,
          lineColorFor: (MiniSectorTone _) => const Color(0xFFFF0000),
          neutralColor: const Color(0xFF888888),
          carColor: const Color(0xFF0000FF),
          closed: closed,
          maxGapS: maxGapS,
        ),
      ),
    ),
  );
}

void main() {
  RenderObject render(WidgetTester tester) => tester.renderObject(
    find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is LapLinePainter,
    ),
  );

  testWidgets('a closed lap draws the chord back across the start line', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_lap(closed: true));

    // Three points: two segments, plus the one closing the loop.
    expect(
      render(tester),
      paints
        ..line()
        ..line()
        ..line(),
    );
  });

  testWidgets('an open lap does not invent that chord', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_lap(closed: false));

    expect(
      render(tester),
      isNot(
        paints
          ..line()
          ..line()
          ..line(),
      ),
    );
  });

  testWidgets('a GPS dropout breaks the line instead of bridging it', (
    WidgetTester tester,
  ) async {
    // Points one second apart; a half-second threshold makes both gaps
    // dropouts, so no segment is drawn and only the car remains.
    await tester.pumpWidget(_lap(closed: false, maxGapS: 0.5));

    expect(render(tester), isNot(paints..line()));
  });

  testWidgets('the lap sits in the middle of a box wider than it is tall', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_lap(closed: false, width: 400));

    // A 200 tall box leaves a 144 square after padding, centred in 400.
    expect(
      render(tester),
      paints
        ..line(p1: const Offset(128, 28), p2: const Offset(272, 28))
        ..line(p1: const Offset(272, 28), p2: const Offset(272, 172)),
    );
  });
}
