import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// A name under the chart, and the metre it is centred on.
typedef SpeedChartLabel = ({double atM, String text});

/// One lap's speed along the track over the speed on the best pass through
/// each sector, with the difference between them washed in.
///
/// Speeds are already in the driver's units: the axis needs round figures in
/// what they read.
class SpeedChart extends StatelessWidget {
  const SpeedChart({
    required this.fromM,
    required this.toM,
    required this.lap,
    required this.best,
    required this.labels,
    required this.semanticLabel,
    this.dividersM = const <double>[],
    this.height = 250,
    super.key,
  });

  /// The stretch of track the width stands for.
  final double fromM;
  final double toM;

  /// Speeds at even steps from [fromM] to [toM]. A null is a place the car
  /// wasn't seen, and leaves a gap.
  final List<double?> lap;
  final List<double?> best;
  final List<SpeedChartLabel> labels;
  final List<double> dividersM;
  final String semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: semanticLabel,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _SpeedPainter(
          chart: this,
          palette: context.palette,
          labelStyle: context.typography.labelSmall!.copyWith(
            fontSize: 12,
            color: context.palette.inkMuted,
          ),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

/// Two to four round speeds between [low] and [high].
@visibleForTesting
List<int> speedAxisTicks(double low, double high) {
  final int step = <int>[
    5,
    10,
    20,
    40,
    50,
    100,
  ].firstWhere((int s) => (high - low) / s < 4, orElse: () => 200);
  return <int>[
    for (int v = (low / step).ceil() * step; v <= high; v += step) v,
  ];
}

class _SpeedPainter extends CustomPainter {
  const _SpeedPainter({
    required this.chart,
    required this.palette,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final SpeedChart chart;
  final AppPalette palette;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  static const double _top = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final List<double> speeds = <double>[
      ...chart.lap.nonNulls,
      ...chart.best.nonNulls,
    ];
    if (speeds.isEmpty || chart.toM <= chart.fromM) return;
    final double scale = textScaler.scale(12) / 12;
    final double right = size.width - 34 * scale;
    final double foot = size.height - 28 * scale;
    final double fastest = speeds.reduce(math.max);
    final double slowest = math.min(speeds.reduce(math.min), fastest - 10);

    double x(double atM) =>
        (atM - chart.fromM) / (chart.toM - chart.fromM) * right;
    double y(double speed) =>
        _top + (fastest - speed) / (fastest - slowest) * (foot - _top - 8);
    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;

    for (final int speed in speedAxisTicks(slowest, fastest)) {
      final double at = y(speed.toDouble());
      canvas.drawLine(Offset(0, at), Offset(right, at), rule);
      final TextPainter label = _layout('$speed');
      label
        ..paint(canvas, Offset(size.width - label.width, at - label.height / 2))
        ..dispose();
    }
    for (final double atM in chart.dividersM) {
      canvas.drawLine(Offset(x(atM), 0), Offset(x(atM), foot), rule);
    }

    List<Offset?> place(List<double?> speeds) => <Offset?>[
      for (int i = 0; i < speeds.length; i++)
        if (speeds[i] case final double v)
          Offset(i / (speeds.length - 1) * right, y(v))
        else
          null,
    ];
    final List<Offset?> lap = place(chart.lap);
    final List<Offset?> best = place(chart.best);
    _drawGap(canvas, lap, best);
    _drawLine(canvas, best, palette.best);
    _drawLine(canvas, lap, palette.ink);
    _drawLabels(canvas, size, right, x);
  }

  void _drawGap(Canvas canvas, List<Offset?> lap, List<Offset?> best) {
    final Path path = Path();
    for (int i = 1; i < math.min(lap.length, best.length); i++) {
      final (Offset?, Offset?, Offset?, Offset?) corners = (
        lap[i - 1],
        lap[i],
        best[i],
        best[i - 1],
      );
      if (corners case (
        final Offset a,
        final Offset b,
        final Offset c,
        final Offset d,
      )) {
        path.addPolygon(<Offset>[a, b, c, d], true);
      }
    }
    canvas.drawPath(
      path,
      Paint()..color = palette.best.withValues(alpha: 0.28),
    );
  }

  void _drawLine(Canvas canvas, List<Offset?> points, Color color) {
    final Path path = Path();
    bool drawing = false;
    for (final Offset? p in points) {
      if (p == null) {
        drawing = false;
      } else if (drawing) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
        drawing = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// In track order, leaving out any that would run into the one before.
  void _drawLabels(
    Canvas canvas,
    Size size,
    double right,
    double Function(double atM) x,
  ) {
    double taken = double.negativeInfinity;
    for (final SpeedChartLabel label in chart.labels) {
      final TextPainter text = _layout(label.text);
      final double left = (x(label.atM) - text.width / 2).clamp(
        0.0,
        math.max(0.0, right - text.width),
      );
      if (left > taken + 4) {
        text.paint(canvas, Offset(left, size.height - text.height));
        taken = left + text.width;
      }
      text.dispose();
    }
  }

  TextPainter _layout(String text) => TextPainter(
    text: TextSpan(text: text, style: labelStyle),
    textDirection: textDirection,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_SpeedPainter old) =>
      old.chart.fromM != chart.fromM ||
      old.chart.toM != chart.toM ||
      !listEquals(old.chart.lap, chart.lap) ||
      !listEquals(old.chart.best, chart.best) ||
      !listEquals(old.chart.labels, chart.labels) ||
      !listEquals(old.chart.dividersM, chart.dividersM) ||
      old.palette != palette ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}
