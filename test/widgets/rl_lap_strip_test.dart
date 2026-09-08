import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_lap_strip.dart';

/// The strip is a painter, so what can be asserted is the geometry it agrees
/// with the hit test on — and that is exactly the part worth pinning: a tap
/// that lands on the wrong dot opens the wrong lap's explanation.
void main() {
  Widget host(
    List<RlLapStripPoint> points, {
    int? medianMs,
    int? bandMs,
    RlLapStripTrend? trend,
    void Function(int lapNumber)? onTapLap,
  }) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SizedBox(
          width: 400,
          child: RlLapStrip(
            points: points,
            medianMs: medianMs,
            bandMs: bandMs,
            trend: trend,
            onTapLap: onTapLap,
          ),
        ),
      ),
    );
  }

  const List<RlLapStripPoint> laps = <RlLapStripPoint>[
    RlLapStripPoint(lapNumber: 1, durationMs: 93_000),
    RlLapStripPoint(lapNumber: 2, durationMs: 91_500, isClean: false),
    RlLapStripPoint(lapNumber: 3, durationMs: 92_000, isBest: true),
    RlLapStripPoint(lapNumber: 4, durationMs: 92_600),
  ];

  testWidgets('the axis is labelled with the first and last lap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(laps));

    expect(find.text('1'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('an excluded lap is drawn at its real time, not dropped', (
    WidgetTester tester,
  ) async {
    int? tapped;
    await tester.pumpWidget(host(laps, onTapLap: (int lap) => tapped = lap));

    // Lap 2 is the quickest time on the strip and is excluded. Hiding it would
    // make the classifier look arbitrary; it sits at the bottom of the axis
    // and answers a tap with its own reason.
    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.tapAt(Offset(box.left + 156, box.top + 10));
    await tester.pump();

    expect(tapped, 2);
  });

  testWidgets('a tap well clear of every dot opens nothing', (
    WidgetTester tester,
  ) async {
    int? tapped;
    await tester.pumpWidget(host(laps, onTapLap: (int lap) => tapped = lap));

    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.tapAt(Offset(box.left + 4, box.top + 4));
    await tester.pump();

    expect(tapped, isNull);
  });

  testWidgets('a session of identical laps still draws', (
    WidgetTester tester,
  ) async {
    // Every lap on the same millisecond would divide by a zero span. The
    // range widens instead, so the dots land on a line through the middle
    // rather than at an undefined height.
    await tester.pumpWidget(
      host(const <RlLapStripPoint>[
        RlLapStripPoint(lapNumber: 1, durationMs: 92_000),
        RlLapStripPoint(lapNumber: 2, durationMs: 92_000),
      ]),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('a band wider than the laps widens the axis to fit it', (
    WidgetTester tester,
  ) async {
    // Read through the hit test, which is the only thing the geometry is
    // shared with: a band the axis did not make room for would run off the top
    // of the chart the score is being explained by, and the dots would not
    // move at all.
    int? tapped;
    await tester.pumpWidget(host(laps, onTapLap: (int lap) => tapped = lap));
    Rect box = tester.getRect(find.byType(CustomPaint).last);

    // Lap 1 is the slowest, so with no band it sits at the foot of the axis.
    final Offset foot = Offset(box.left + 44, box.bottom - 10);
    await tester.tapAt(foot);
    await tester.pump();
    expect(tapped, 1);

    tapped = null;
    await tester.pumpWidget(
      host(
        laps,
        medianMs: 92_275,
        bandMs: 4000,
        onTapLap: (int lap) => tapped = lap,
      ),
    );
    box = tester.getRect(find.byType(CustomPaint).last);

    // The same point now misses: the axis stretched to hold a ±4s band, and
    // every lap moved toward the middle of it.
    await tester.tapAt(foot);
    await tester.pump();
    expect(tapped, isNull);
  });

  testWidgets('an empty strip is a gap, not a crash', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(const <RlLapStripPoint>[]));

    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
