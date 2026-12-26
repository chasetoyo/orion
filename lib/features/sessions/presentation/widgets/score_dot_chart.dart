import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';

/// One dot on a [ScoreDotChart]: a time, the colour its legend gives it, and
/// what to call it when selected — "Lap 3", "Aug 17".
@immutable
class ScoreDotPoint {
  const ScoreDotPoint({
    required this.milliseconds,
    required this.color,
    required this.label,
  });

  final int milliseconds;
  final Color color;
  final String label;
}

/// A legend entry under the chart.
typedef ScoreDotLegend = ({Color color, String label});

/// A straight line from the first dot's column to the last's, in time.
typedef ScoreDotTrend = ({double startMs, double endMs});

/// Times as dots, one per lap or session, with one tapped dot read out above
/// the plot.
///
/// The three score screens that chart lap times share this: Consistency
/// shades a band around the mean, Improvement draws its fitted line, Pace a
/// reference. **Quicker is higher.** A lap time is a number where less is
/// better, and a chart whose rising dots meant "getting slower" would read
/// backwards to every driver who looked at it.
class ScoreDotChart extends StatefulWidget {
  const ScoreDotChart({
    required this.header,
    required this.points,
    required this.legend,
    required this.startLabel,
    required this.endLabel,
    this.axisLabel,
    this.initialIndex,
    this.bandMs,
    this.meanMs,
    this.referenceMs,
    this.referenceLabel,
    this.trend,
    this.footnote,
    super.key,
  });

  /// What the readout is — "Lap time", "Best lap".
  final String header;
  final List<ScoreDotPoint> points;
  final List<ScoreDotLegend> legend;

  /// Under the first and last columns, and optionally the middle.
  final String startLabel;
  final String endLabel;
  final String? axisLabel;

  /// Selected on first build; the last point when null.
  final int? initialIndex;

  /// The shaded band, as low and high times.
  final (double, double)? bandMs;
  final double? meanMs;
  final double? referenceMs;
  final String? referenceLabel;
  final ScoreDotTrend? trend;
  final String? footnote;

  static const double plotHeight = 196;

  /// The slowest of [times] the scale stretches to reach.
  ///
  /// One lap spent behind a safety car would otherwise flatten a season of
  /// real ones into a line. Anything past the usual outlier fence is pinned to
  /// the foot of the plot instead, and still reads out its own time.
  @visibleForTesting
  static int slowestInScale(List<int> times) {
    final List<int> sorted = <int>[...times]..sort();
    // Quartiles of a handful of laps say nothing about which is the odd one.
    if (sorted.length < 8) return sorted.last;
    final int q1 = sorted[sorted.length ~/ 4];
    final int q3 = sorted[sorted.length * 3 ~/ 4];
    // Floored, so near-identical laps don't push an ordinary one off.
    final double fence = q3 + math.max((q3 - q1) * 1.5, 3000);
    return sorted.lastWhere((int ms) => ms <= fence);
  }

  @override
  State<ScoreDotChart> createState() => _ScoreDotChartState();
}

class _ScoreDotChartState extends State<ScoreDotChart> {
  late int _selected = _initial();

  int _initial() {
    final int last = widget.points.length - 1;
    final int? wanted = widget.initialIndex;
    return wanted == null ? last : wanted.clamp(0, last);
  }

  @override
  void didUpdateWidget(ScoreDotChart old) {
    super.didUpdateWidget(old);
    if (old.points.length != widget.points.length) _selected = _initial();
  }

  static String _spoken(ScoreDotPoint point) =>
      '${point.label}, ${LapTime.fromMilliseconds(point.milliseconds).label}';

  void _select(int index) {
    if (index == _selected) return;
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    if (widget.points.isEmpty) return const SizedBox.shrink();
    final ScoreDotPoint selected = widget.points[_selected];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Readout(header: widget.header, point: selected),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final _Geometry geometry = _Geometry(
              width: constraints.maxWidth,
              chart: widget,
            );
            final int last = widget.points.length - 1;
            return Semantics(
              slider: true,
              label: widget.header,
              value: _spoken(selected),
              increasedValue: _selected < last
                  ? _spoken(widget.points[_selected + 1])
                  : null,
              decreasedValue: _selected > 0
                  ? _spoken(widget.points[_selected - 1])
                  : null,
              onIncrease: _selected < last
                  ? () => _select(_selected + 1)
                  : null,
              onDecrease: _selected > 0 ? () => _select(_selected - 1) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (TapDownDetails d) =>
                    _select(geometry.nearest(d.localPosition.dx)),
                onHorizontalDragUpdate: (DragUpdateDetails d) =>
                    _select(geometry.nearest(d.localPosition.dx)),
                child: CustomPaint(
                  size: Size(
                    constraints.maxWidth,
                    ScoreDotChart.plotHeight + _Geometry.axisBand,
                  ),
                  painter: _DotPainter(
                    chart: widget,
                    geometry: geometry,
                    selected: _selected,
                    palette: palette,
                    labelStyle: context.typography.labelSmall!.copyWith(
                      fontSize: 12,
                      color: palette.inkMuted,
                    ),
                    overlayStyle: context.typography.labelSmall!.copyWith(
                      fontSize: 11,
                      color: palette.inkMuted,
                    ),
                    textDirection: Directionality.of(context),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        _Legend(entries: widget.legend),
        if (widget.footnote case final String footnote) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            footnote,
            style: context.typography.bodySmall?.copyWith(
              fontSize: 12,
              color: palette.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.header, required this.point});

  final String header;
  final ScoreDotPoint point;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Expanded(
          child: Text(
            header,
            style: context.typography.bodyMedium?.copyWith(
              fontSize: 14,
              color: palette.inkMuted,
            ),
          ),
        ),
        Text(
          point.label,
          style: context.typography.labelSmall?.copyWith(
            fontSize: 12,
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
        Text(
          LapTime.fromMilliseconds(point.milliseconds).shortLabel,
          style: AppTypography.numeric(
            size: 20,
            color: palette.ink,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.entries});

  final List<ScoreDotLegend> entries;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = context.typography.bodySmall?.copyWith(
      color: context.palette.inkMuted,
    );
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        for (final ScoreDotLegend entry in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: entry.color,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 10),
              ),
              const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
              Text(entry.label, style: style),
            ],
          ),
      ],
    );
  }
}

/// Where everything sits, worked out once per layout so the painter and the
/// tap handler agree on which column is which.
class _Geometry {
  _Geometry({required this.width, required ScoreDotChart chart}) {
    final List<int> times = <int>[
      for (final ScoreDotPoint p in chart.points) p.milliseconds,
    ];
    final List<double> values = <double>[
      times.reduce(math.min).toDouble(),
      ScoreDotChart.slowestInScale(times).toDouble(),
      if (chart.bandMs case (final double low, final double high)) ...<double>[
        low,
        high,
      ],
      ?chart.referenceMs,
      if (chart.trend case final ScoreDotTrend t) ...<double>[
        t.startMs,
        t.endMs,
      ],
    ];
    final double low = values.reduce((double a, double b) => a < b ? a : b);
    final double high = values.reduce((double a, double b) => a > b ? a : b);
    // A pad either side so the extreme dots aren't cut by the plot's edge, a
    // floor on it so one lap doesn't fill the chart, and the result rounded
    // out to the tenth because the axis labels read in tenths.
    final double pad = ((high - low) * 0.05).clamp(150, double.infinity);
    fastestMs = ((low - pad) / 100).floorToDouble() * 100;
    slowestMs = ((high + pad) / 100).ceilToDouble() * 100;
    count = times.length;
    fastestIndex = times.indexOf(times.reduce(math.min));
  }

  final double width;
  late final double fastestMs;
  late final double slowestMs;
  late final int count;
  late final int fastestIndex;

  /// Room on the left for the time labels, below for the axis labels.
  static const double left = 44;
  static const double right = 8;
  static const double top = 8;
  static const double axisBand = 18;

  double get plotRight => width - right;
  double get bottom => ScoreDotChart.plotHeight;

  double x(int index) => count <= 1
      ? (left + plotRight) / 2
      : left + index * (plotRight - left) / (count - 1);

  /// Shrinks with the columns, so a season of sessions stays separate dots.
  double get dotRadius => count <= 1
      ? _maxDot
      : ((plotRight - left) / (count - 1) * 0.45).clamp(_minDot, _maxDot);

  static const double _minDot = 2;
  static const double _maxDot = 6;

  bool isOffScale(int ms) => ms > slowestMs;

  /// Quicker is higher: the fastest time sits at the top of the plot.
  double y(double ms) =>
      top + (ms - fastestMs) / (slowestMs - fastestMs) * (bottom - 12 - top);

  /// Where a point is drawn: on the scale, or pinned to its foot.
  double pointY(int ms) => y(math.min(ms.toDouble(), slowestMs));

  int nearest(double dx) {
    int best = 0;
    double distance = double.infinity;
    for (int i = 0; i < count; i++) {
      final double d = (x(i) - dx).abs();
      if (d < distance) {
        distance = d;
        best = i;
      }
    }
    return best;
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.chart,
    required this.geometry,
    required this.selected,
    required this.palette,
    required this.labelStyle,
    required this.overlayStyle,
    required this.textDirection,
  });

  final ScoreDotChart chart;
  final _Geometry geometry;
  final int selected;
  final AppPalette palette;

  /// Axis times and the column labels under the plot.
  final TextStyle labelStyle;

  /// The smaller type laid over the plot: band edges, the reference, LAP.
  final TextStyle overlayStyle;
  final TextDirection textDirection;

  /// The quickest dot is the one every legend names, so it stays findable
  /// however small its neighbours get.
  static const double _minFastestDot = 4;

  /// An axis extent to the tenth — "1:44.8". The axis is a scale, not a lap,
  /// so it reads coarser than the times plotted on it.
  static String _tenths(double ms) {
    final int tenths = (ms / 100).round();
    final int minutes = tenths ~/ 600;
    final int rest = tenths % 600;
    final String seconds = (rest ~/ 10).toString().padLeft(2, '0');
    return '$minutes:$seconds.${rest % 10}';
  }

  @override
  void paint(Canvas canvas, Size size) {
    final _Geometry g = geometry;
    final Color overlay = palette.accent;
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = overlay;

    if (chart.bandMs case (final double low, final double high)) {
      final double top = g.y(low);
      final double bottom = g.y(high);
      canvas.drawRect(
        Rect.fromLTRB(_Geometry.left, top, g.plotRight, bottom),
        Paint()..color = overlay.withValues(alpha: 0.22),
      );
      final Paint edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = overlay.withValues(alpha: 0.7);
      _dashed(canvas, top, edge);
      _dashed(canvas, bottom, edge);
      // The band's own edges, named inside it so a driver can read "laps
      // between these two times" without the axis.
      final TextStyle bandStyle = overlayStyle.copyWith(color: overlay);
      _text(
        canvas,
        LapTime.fromMilliseconds(low.round()).shortLabel,
        Offset(g.plotRight - 4, top + 2),
        bandStyle,
        alignEnd: true,
      );
      _text(
        canvas,
        LapTime.fromMilliseconds(high.round()).shortLabel,
        Offset(g.plotRight - 4, bottom - 4),
        bandStyle,
        alignEnd: true,
        above: true,
      );
    }

    if (chart.meanMs case final double mean) {
      final double y = g.y(mean);
      canvas.drawLine(Offset(_Geometry.left, y), Offset(g.plotRight, y), line);
    }

    if (chart.referenceMs case final double reference) {
      final double y = g.y(reference);
      _dashed(canvas, y, line, dash: 5, gap: 4);
      if (chart.referenceLabel case final String label) {
        _text(
          canvas,
          label,
          Offset(g.plotRight - 4, y - 4),
          overlayStyle.copyWith(color: overlay),
          alignEnd: true,
          above: true,
        );
      }
    }

    if (chart.trend case final ScoreDotTrend trend) {
      final Offset from = Offset(g.x(0), g.y(trend.startMs));
      final Offset to = Offset(g.x(g.count - 1), g.y(trend.endMs));
      _dashedSegment(
        canvas,
        from,
        to,
        Paint()
          ..color = overlay
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawLine(
      Offset(_Geometry.left, g.bottom),
      Offset(g.plotRight, g.bottom),
      Paint()
        ..color = palette.hairline
        ..strokeWidth = 1,
    );

    final ScoreDotPoint chosen = chart.points[selected];
    final Offset chosenAt = Offset(
      g.x(selected),
      g.pointY(chosen.milliseconds),
    );
    canvas.drawLine(
      chosenAt,
      Offset(chosenAt.dx, g.bottom),
      Paint()
        ..color = overlay.withValues(alpha: 0.6)
        ..strokeWidth = 1.5,
    );

    final double radius = g.dotRadius;
    for (int i = 0; i < chart.points.length; i++) {
      if (i != g.fastestIndex) _point(canvas, i, radius);
    }
    // Last, so a neighbour can't cover it.
    _point(canvas, g.fastestIndex, math.max(radius, _minFastestDot));
    canvas.drawCircle(
      chosenAt,
      radius + 5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = overlay,
    );

    _text(
      canvas,
      _tenths(g.fastestMs),
      const Offset(4, _Geometry.top - 4),
      labelStyle,
    );
    _text(
      canvas,
      _tenths(g.slowestMs),
      Offset(4, g.bottom - 6),
      labelStyle,
      above: true,
    );

    final double axisY = g.bottom + 2;
    // Lap numbers centre under their column; dates are wider than a column
    // and anchor to the plot's edges instead.
    _text(
      canvas,
      chart.startLabel,
      Offset(g.x(0), axisY),
      labelStyle,
      center: chart.axisLabel != null,
    );
    _text(
      canvas,
      chart.endLabel,
      Offset(g.x(g.count - 1), axisY),
      labelStyle,
      center: chart.axisLabel != null,
      alignEnd: chart.axisLabel == null,
    );
    if (chart.axisLabel case final String axis) {
      _text(
        canvas,
        axis,
        Offset((_Geometry.left + g.plotRight) / 2, axisY),
        overlayStyle.copyWith(letterSpacing: 1.6),
        center: true,
      );
    }
  }

  /// A dot, or an arrow pointing off the foot of the plot for a time slower
  /// than the scale reaches.
  void _point(Canvas canvas, int index, double radius) {
    final ScoreDotPoint point = chart.points[index];
    final Offset at = Offset(
      geometry.x(index),
      geometry.pointY(point.milliseconds),
    );
    final Paint paint = Paint()..color = point.color;
    if (!geometry.isOffScale(point.milliseconds)) {
      canvas.drawCircle(at, radius, paint);
      return;
    }
    const double arrow = 5;
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - arrow, at.dy - arrow)
        ..lineTo(at.dx + arrow, at.dy - arrow)
        ..lineTo(at.dx, at.dy + arrow)
        ..close(),
      paint,
    );
  }

  void _dashed(
    Canvas canvas,
    double y,
    Paint paint, {
    double dash = 4,
    double gap = 4,
  }) {
    for (double x = _Geometry.left; x < geometry.plotRight; x += dash + gap) {
      final double end = (x + dash).clamp(x, geometry.plotRight);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  void _dashedSegment(Canvas canvas, Offset from, Offset to, Paint paint) {
    const double dash = 6;
    const double gap = 5;
    final double length = (to - from).distance;
    if (length == 0) return;
    final Offset step = (to - from) / length;
    for (double d = 0; d < length; d += dash + gap) {
      final double end = (d + dash).clamp(0, length);
      canvas.drawLine(from + step * d, from + step * end, paint);
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    bool alignEnd = false,
    bool center = false,
    bool above = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
    )..layout();
    double dx = at.dx;
    if (alignEnd) dx -= painter.width;
    if (center) dx -= painter.width / 2;
    final double dy = above ? at.dy - painter.height : at.dy;
    painter
      ..paint(canvas, Offset(dx, dy))
      ..dispose();
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.chart != chart ||
      old.selected != selected ||
      old.palette != palette ||
      old.geometry.width != geometry.width ||
      old.labelStyle != labelStyle ||
      old.overlayStyle != overlayStyle;
}
