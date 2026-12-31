import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_scrubber.dart';

void main() {
  const double travel = 400 - 16;
  late double progress;
  late List<String> calls;

  Future<Rect> open(WidgetTester tester, double at) async {
    progress = at;
    calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Center(
          child: SizedBox(
            width: 400,
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) =>
                  RlScrubber(
                    progress: progress,
                    onScrubStart: () => calls.add('start'),
                    onScrub: (double value) => setState(() => progress = value),
                    onScrubEnd: () => calls.add('end'),
                  ),
            ),
          ),
        ),
      ),
    );
    return tester.getRect(find.byType(RlScrubber));
  }

  testWidgets('a swipe moves the thumb with the finger from anywhere', (
    WidgetTester tester,
  ) async {
    final Rect bar = await open(tester, 0.5);

    // The first of a drag goes on telling it from a tap.
    // Back from well ahead of the thumb: it goes back, not to the finger.
    await tester.dragFrom(
      bar.centerRight - const Offset(10, 0),
      const Offset(-travel / 4 - kDragSlopDefault, 0),
    );
    expect(progress, closeTo(0.25, 0.001));
    await tester.pump();
    await tester.dragFrom(
      bar.centerRight - const Offset(200, 0),
      const Offset(travel / 4 + kDragSlopDefault, 0),
    );
    expect(progress, closeTo(0.5, 0.001));
    expect(calls, <String>['start', 'end', 'start', 'end']);
  });

  testWidgets('it leaves the end as soon as the finger turns back', (
    WidgetTester tester,
  ) async {
    final Rect bar = await open(tester, 0.9);
    final TestGesture finger = await tester.startGesture(bar.center);
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(150, 0));
    expect(progress, 1);
    await finger.moveBy(const Offset(-travel / 10, 0));
    expect(progress, closeTo(0.9, 0.001));
    await finger.up();
  });

  testWidgets('a tap goes there', (WidgetTester tester) async {
    final Rect bar = await open(tester, 0);
    await tester.tapAt(bar.centerLeft + const Offset(8 + travel * 0.75, 0));
    expect(progress, closeTo(0.75, 0.001));
    expect(calls, <String>['start', 'end']);
  });
}
