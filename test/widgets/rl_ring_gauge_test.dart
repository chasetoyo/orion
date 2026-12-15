import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_ring_gauge.dart';

/// Floating-point slack. Everything asserted here is exact arithmetic on
/// powers of two, so this only absorbs the last bit.
const double _epsilon = 0.001;

/// One `drawArc` call, kept as the numbers that decide where it lands.
class _Arc {
  const _Arc({
    required this.rect,
    required this.start,
    required this.sweep,
    required this.strokeWidth,
  });

  final Rect rect;
  final double start;
  final double sweep;
  final double strokeWidth;

  /// The box a *half* sweep actually covers, stroke caps included.
  ///
  /// [rect] is the whole circle and so overstates it by half: a sweep that
  /// runs clockwise from the left-hand end passes over the top and stops at
  /// the centre line, and an anticlockwise one passes under the bottom and
  /// stops there too. Which side of the origin that lands on is the thing
  /// this widget got wrong, so it is what the tests measure.
  Rect get paintedHalf {
    final Offset centre = rect.center;
    final double radius = rect.width / 2;
    final double cap = strokeWidth / 2;
    return Rect.fromLTRB(
      centre.dx - radius - cap,
      (sweep > 0 ? centre.dy - radius : centre.dy) - cap,
      centre.dx + radius + cap,
      (sweep > 0 ? centre.dy : centre.dy + radius) + cap,
    );
  }
}

/// A canvas that keeps its arcs instead of drawing them. The painter touches
/// nothing else, so [noSuchMethod] swallowing the rest is safe.
class _ArcRecorder implements Canvas {
  final List<_Arc> arcs = <_Arc>[];

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) {
    arcs.add(
      _Arc(
        rect: rect,
        start: startAngle,
        sweep: sweepAngle,
        strokeWidth: paint.strokeWidth,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  /// Pumps [gauge] and replays its painter onto a recorder, at the size the
  /// widget itself laid out — the box it promises to stay inside.
  Future<List<_Arc>> arcsOf(WidgetTester tester, RlRingGauge gauge) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: Center(child: gauge)),
      ),
    );

    final CustomPaint paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(RlRingGauge),
        matching: find.byType(CustomPaint),
      ),
    );
    final _ArcRecorder canvas = _ArcRecorder();
    paint.painter!.paint(canvas, tester.getSize(find.byType(RlRingGauge)));
    return canvas.arcs;
  }

  void expectInside(Rect painted, Size box) {
    expect(painted.left, greaterThanOrEqualTo(-_epsilon));
    expect(painted.top, greaterThanOrEqualTo(-_epsilon));
    expect(painted.right, lessThanOrEqualTo(box.width + _epsilon));
    expect(painted.bottom, lessThanOrEqualTo(box.height + _epsilon));
  }

  group('half gauge', () {
    // The bug this pins: the semicircle was drawn on the far side of its own
    // origin, so the whole arc floated a radius above the widget and painted
    // over — and was cropped by — whatever sat there.
    testWidgets('a dome paints inside the box it reserves', (
      WidgetTester tester,
    ) async {
      final List<_Arc> arcs = await arcsOf(
        tester,
        const RlRingGauge.half(
          value: 1,
          size: 120,
          strokeWidth: 12,
          flipped: true,
        ),
      );
      final Size box = tester.getSize(find.byType(RlRingGauge));

      expect(box, const Size(120, 66));
      expect(arcs, hasLength(2));
      for (final _Arc arc in arcs) {
        expectInside(arc.paintedHalf, box);
      }
      // A dome fills its box: the apex touches the top, the feet the bottom.
      expect(arcs.first.paintedHalf.top, closeTo(0, _epsilon));
      expect(arcs.first.paintedHalf.bottom, closeTo(box.height, _epsilon));
    });

    testWidgets('a bowl paints inside the box it reserves', (
      WidgetTester tester,
    ) async {
      final List<_Arc> arcs = await arcsOf(
        tester,
        const RlRingGauge.half(value: 1, size: 120, strokeWidth: 12),
      );
      final Size box = tester.getSize(find.byType(RlRingGauge));

      expect(box, const Size(120, 66));
      expect(arcs, hasLength(2));
      for (final _Arc arc in arcs) {
        expectInside(arc.paintedHalf, box);
      }
    });

    // The scale beside the overall gauge is positioned off this: a label sits
    // on the foot it names.
    testWidgets("a dome's feet rest half a stroke above the flat edge", (
      WidgetTester tester,
    ) async {
      final List<_Arc> arcs = await arcsOf(
        tester,
        const RlRingGauge.half(
          value: 0.5,
          size: 120,
          strokeWidth: 12,
          flipped: true,
        ),
      );
      final Size box = tester.getSize(find.byType(RlRingGauge));

      expect(arcs.first.rect.center.dy, closeTo(box.height - 6, _epsilon));
    });

    testWidgets('the fill grows from the left-hand end', (
      WidgetTester tester,
    ) async {
      final List<_Arc> arcs = await arcsOf(
        tester,
        const RlRingGauge.half(
          value: 0.25,
          size: 120,
          strokeWidth: 12,
          flipped: true,
        ),
      );

      // Track first, then the value over it. Both start at the same end, so a
      // quarter score reads a quarter of the way up the left branch.
      expect(arcs, hasLength(2));
      expect(arcs.last.start, closeTo(math.pi, _epsilon));
      expect(arcs.last.sweep, closeTo(math.pi / 4, _epsilon));
    });

    testWidgets('a zero value draws the track and nothing over it', (
      WidgetTester tester,
    ) async {
      final List<_Arc> arcs = await arcsOf(
        tester,
        const RlRingGauge.half(
          value: 0,
          size: 120,
          strokeWidth: 12,
          flipped: true,
        ),
      );

      expect(arcs, hasLength(1));
    });
  });
}
