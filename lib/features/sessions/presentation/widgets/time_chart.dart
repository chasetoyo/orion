import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../application/lap_scale.dart';
import 'lap_graph.dart';

/// One column of a [TimeChart]: a time and what it is called under the axis.
/// "9", "28 Dec".
typedef TimeChartPoint = ({int ms, String label});

/// Times as a full-width graph a driver can tap through, one lap or one day a
/// column. **Quicker is higher.**
///
/// The page's version of [LapGraph]: the same line and dots, with a time axis
/// on the right, names underneath and one column chosen. What is chosen is the
/// caller's to keep, because the rest of the page follows it.
class TimeChart extends StatelessWidget {
  const TimeChart({
    required this.points,
    required this.selected,
    required this.onSelected,
    required this.semanticLabel,
    this.height = 260,
    this.filled = false,
    this.bandMs,
    this.meanMs,
    this.trend,
    super.key,
  });

  /// Never empty.
  final List<TimeChartPoint> points;
  final int selected;
  final ValueChanged<int> onSelected;
  final String semanticLabel;
  final double height;

  /// Whether the area under the line is washed.
  final bool filled;

  /// A shaded range, as low and high times.
  final (double, double)? bandMs;

  /// Dotted across the plot.
  final double? meanMs;
  final LapGraphTrend? trend;

  static String _spoken(TimeChartPoint point) =>
      '${point.label}, ${LapTime.fromMilliseconds(point.ms).shortLabel}';

  void _select(int index) {
    if (index == selected) return;
    AppHaptics.selection();
    onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final int last = points.length - 1;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final _Geometry geometry = _Geometry(
          chart: this,
          width: constraints.maxWidth,
          textScale: scaler.scale(12) / 12,
        );
        return Semantics(
          slider: true,
          label: semanticLabel,
          value: _spoken(points[selected]),
          increasedValue: selected < last
              ? _spoken(points[selected + 1])
              : null,
          decreasedValue: selected > 0 ? _spoken(points[selected - 1]) : null,
          onIncrease: selected < last ? () => _select(selected + 1) : null,
          onDecrease: selected > 0 ? () => _select(selected - 1) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: (TapDownDetails d) =>
                _select(geometry.nearest(d.localPosition.dx)),
            onHorizontalDragUpdate: (DragUpdateDetails d) =>
                _select(geometry.nearest(d.localPosition.dx)),
            child: CustomPaint(
              size: Size(constraints.maxWidth, height),
              painter: _ChartPainter(
                chart: this,
                geometry: geometry,
                palette: context.palette,
                labelStyle: context.typography.labelSmall!.copyWith(
                  fontSize: 12,
                  color: context.palette.inkMuted,
                ),
                textScaler: scaler,
                textDirection: Directionality.of(context),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Whole-number gaps between axis lines, in milliseconds.
const List<int> _steps = <int>[
  200, 500, 1000, 2000, 5000, 10000, 15000, 30000, 60000, 120000, 300000, //
];

/// Two to four round times between [fastestMs] and [slowestMs].
@visibleForTesting
List<int> timeAxisTicks(double fastestMs, double slowestMs) {
  final double span = slowestMs - fastestMs;
  final int step = _steps.firstWhere(
    (int s) => span / s < 4,
    orElse: () => _steps.last,
  );
  return <int>[
    for (int ms = (fastestMs / step).ceil() * step; ms <= slowestMs; ms += step)
      ms,
  ];
}

/// Where everything sits, worked out once per layout so the painter and the
/// tap handler agree on which column is which.
class _Geometry {
  _Geometry({
    required TimeChart chart,
    required this.width,
    required this.textScale,
  }) : height = chart.height,
       count = chart.points.length {
    final List<int> times = <int>[
      for (final TimeChartPoint p in chart.points) p.ms,
    ];
    final List<double> values = <double>[
      times.reduce(math.min).toDouble(),
      slowestInScale(times).toDouble(),
      if (chart.bandMs case (final double low, final double high)) ...<double>[
        low,
        high,
      ],
      if (chart.trend case final LapGraphTrend t) ...<double>[t.fromMs, t.toMs],
    ];
    fastestMs = values.reduce(math.min);
    // A floor, so laps a hundredth apart don't fill the chart.
    slowestMs = math.max(values.reduce(math.max), fastestMs + 400);
    _footMs = times.any(isPinned)
        ? fastestMs + (slowestMs - fastestMs) / inScaleShare
        : slowestMs;
    ticks = timeAxisTicks(fastestMs, slowestMs);
  }

  final double width;
  final double height;
  final double textScale;
  final int count;
  late final double fastestMs;
  late final double slowestMs;

  /// The time at the plot's bottom edge.
  late final double _footMs;
  late final List<int> ticks;

  static const double _top = 14;

  /// Between the outermost columns and the plot's edges.
  static const double _side = 12;

  double get right => width - 46 * textScale;
  double get foot => height - 34 * textScale;
  double get _bottom => foot - 6;

  double x(int index) => count <= 1
      ? right / 2
      : _side + index * (right - 2 * _side) / (count - 1);

  double get column => count <= 1 ? right : (right - 2 * _side) / (count - 1);

  /// Too slow for the scale, so it rests on the foot.
  bool isPinned(num ms) => ms > slowestMs;

  double y(double ms) =>
      _top +
      (((isPinned(ms) ? _footMs : ms) - fastestMs) / (_footMs - fastestMs))
              .clamp(0.0, 1.0) *
          (_bottom - _top);

  int nearest(double dx) =>
      count <= 1 ? 0 : ((dx - _side) / column).round().clamp(0, count - 1);
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.chart,
    required this.geometry,
    required this.palette,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final TimeChart chart;
  final _Geometry geometry;
  final AppPalette palette;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  static const double _maxDot = 4.5;
  static const double _minDot = 2;
  static const double _chosenDot = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final _Geometry g = geometry;
    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;

    for (final int ms in g.ticks) {
      final double y = g.y(ms.toDouble());
      canvas.drawLine(Offset(0, y), Offset(g.right, y), rule);
      final TextPainter label = _layout(_tick(ms), labelStyle);
      label
        ..paint(canvas, Offset(size.width - label.width, y - label.height / 2))
        ..dispose();
    }

    if (chart.bandMs case (final double low, final double high)) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          g.y(low),
          g.right,
          g.y(high),
          const Radius.circular(10),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.18),
      );
    }
    if (chart.meanMs case final double mean) {
      final double y = g.y(mean);
      paintDottedLine(canvas, Offset(0, y), Offset(g.right, y), palette.accent);
    }

    final List<Offset> dots = <Offset>[
      for (int i = 0; i < chart.points.length; i++)
        Offset(g.x(i), g.y(chart.points[i].ms.toDouble())),
    ];
    // Past a pinned lap rather than down to it: that drop would be most of the
    // graph, and no scale it could be read against.
    final List<Offset> line = <Offset>[
      for (final (int i, Offset at) in dots.indexed)
        if (!g.isPinned(chart.points[i].ms)) at,
    ];
    if (chart.filled && line.length > 1) {
      canvas.drawPath(
        Path()..addPolygon(<Offset>[
          Offset(line.first.dx, g.foot),
          ...line,
          Offset(line.last.dx, g.foot),
        ], true),
        Paint()..color = palette.accent.withValues(alpha: 0.13),
      );
    }
    if (chart.trend case final LapGraphTrend t) {
      paintDottedLine(
        canvas,
        Offset(g.x(t.fromIndex), g.y(t.fromMs)),
        Offset(g.x(t.toIndex), g.y(t.toMs)),
        palette.inkMuted,
      );
    }

    final int chosen = chart.selected;
    canvas
      ..drawLine(
        Offset(g.x(chosen), 6),
        Offset(g.x(chosen), g.foot),
        Paint()
          ..color = palette.inkMuted
          ..strokeWidth = 1,
      )
      ..drawPath(
        Path()..addPolygon(line, false),
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );

    int best = 0;
    for (int i = 1; i < chart.points.length; i++) {
      if (chart.points[i].ms < chart.points[best].ms) best = i;
    }
    // Shrinks with the columns, so a season of days stays separate dots.
    final double radius = (g.column * 0.3).clamp(_minDot, _maxDot);
    void dot(int i, double r, Color color) => canvas
      ..drawCircle(dots[i], r + 2, Paint()..color = palette.canvas)
      ..drawCircle(dots[i], r, Paint()..color = color);
    for (int i = 0; i < dots.length; i++) {
      if (i != best && i != chosen) {
        dot(
          i,
          radius,
          g.isPinned(chart.points[i].ms) ? palette.inkMuted : palette.accent,
        );
      }
    }
    // Last, so a neighbour can't cover either.
    if (best != chosen) dot(best, math.max(radius, _maxDot), palette.success);
    dot(chosen, _chosenDot, chosen == best ? palette.success : palette.ink);

    _names(canvas, size);
  }

  /// The chosen name always, then the two ends, then whatever fits between.
  void _names(Canvas canvas, Size size) {
    final _Geometry g = geometry;
    final List<Rect> taken = <Rect>[];
    final Set<int> order = <int>{
      chart.selected,
      0,
      chart.points.length - 1,
      for (int i = 0; i < chart.points.length; i++) i,
    };
    for (final int i in order) {
      final bool chosen = i == chart.selected;
      final TextPainter label = _layout(
        chart.points[i].label,
        chosen
            ? labelStyle.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w700,
              )
            : labelStyle,
      );
      final double pad = chosen ? 8 : 2;
      final double width = math.max(label.width + 2 * pad, chosen ? 26 : 0);
      final double height = label.height + 6;
      final double left = (g.x(i) - width / 2).clamp(
        0.0,
        math.max(0.0, g.right - width),
      );
      final Rect box = Rect.fromLTWH(left, size.height - height, width, height);
      if (label.text!.toPlainText().isNotEmpty &&
          !taken.any((Rect r) => r.inflate(1).overlaps(box))) {
        taken.add(box);
        if (chosen) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(box, Radius.circular(height / 2)),
            Paint()..color = palette.quietFill,
          );
        }
        label.paint(
          canvas,
          box.center - Offset(label.width / 2, label.height / 2),
        );
      }
      label.dispose();
    }
  }

  /// "2:08", with a tenth only when the axis is that fine.
  String _tick(int ms) {
    final LapTime time = LapTime.fromMilliseconds(ms);
    final bool whole = geometry.ticks.every((int t) => t % 1000 == 0);
    return whole && !time.isUnderMinute ? time.clockLabel : time.tenthsLabel;
  }

  TextPainter _layout(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: textDirection,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_ChartPainter old) =>
      !listEquals(old.chart.points, chart.points) ||
      old.chart.selected != chart.selected ||
      old.chart.filled != chart.filled ||
      old.chart.bandMs != chart.bandMs ||
      old.chart.meanMs != chart.meanMs ||
      old.chart.trend != chart.trend ||
      old.geometry.width != geometry.width ||
      old.geometry.height != geometry.height ||
      old.palette != palette ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}
