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
            lapLabel: (int lapNumber) => 'Lap $lapNumber',
            excludedLabel: 'Not counted',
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

  testWidgets('the strip opens reading out the last lap driven', (
    WidgetTester tester,
  ) async {
    // Not blank until touched: a readout that appears on first contact shoves
    // the chart down the screen under the thumb that was aiming at it.
    await tester.pumpWidget(host(laps));

    expect(find.text('Lap 4'), findsOneWidget);
    expect(find.text('1:32.60'), findsOneWidget);
  });

  testWidgets('dragging walks the readout lap by lap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(laps));

    // Dragging to the left-hand end of the plot lands on lap 1, whatever
    // height the thumb is at: the scrub snaps by lap, not by dot.
    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.dragFrom(
      box.centerRight - const Offset(12, 0),
      Offset(-box.width, 0),
    );
    await tester.pump();

    expect(find.text('Lap 1'), findsOneWidget);
    expect(find.text('1:33.00'), findsOneWidget);
  });

  testWidgets('a lap the score left out says so in the readout', (
    WidgetTester tester,
  ) async {
    // Lap 2 is excluded and is the quickest time on the strip. Reading it out
    // as a bare figure would hand the driver a personal best the score never
    // counted.
    await tester.pumpWidget(host(laps));

    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.tapAt(Offset(box.left + 156, box.center.dy));
    await tester.pump();

    expect(find.text('Lap 2'), findsOneWidget);
    expect(find.text('NOT COUNTED'), findsOneWidget);
  });

  testWidgets('an excluded lap is drawn at its real time, not dropped', (
    WidgetTester tester,
  ) async {
    int? tapped;
    await tester.pumpWidget(host(laps, onTapLap: (int lap) => tapped = lap));

    // Lap 2 is the quickest time on the strip and is excluded. Hiding it would
    // make the classifier look arbitrary; it sits at the origin — the foot of
    // the axis, where the quickest time is — and answers a tap with its own
    // reason.
    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.tapAt(Offset(box.left + 156, box.bottom - 10));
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

    // Lap 1 is the slowest, so with no band it sits at the top of the axis.
    final Offset crest = Offset(box.left + 44, box.top + 10);
    await tester.tapAt(crest);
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
    await tester.tapAt(crest);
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
