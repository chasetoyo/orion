import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// One trace: a value per sample, in the same order as the x positions.
///
/// Nulls are gaps, not zeros — an engine channel has no value until it first
/// reports, and drawing a zero there would be a reading the car never gave.
@immutable
class RlChannelSeries {
  const RlChannelSeries({
    required this.label,
    required this.values,
    required this.color,
    this.decimals = 1,
  });

  final String label;
  final List<double?> values;
  final Color color;
  final int decimals;

  /// Whether there is anything worth drawing.
  bool get hasData => values.any((double? v) => v != null);
}

/// A multi-series chart with a playhead, for lap playback.
///
/// **Each series is normalised to its own range.** Engine RPM runs to five
/// figures and a lateral-G trace to two decimal places; on one shared scale the
/// G trace would be a flat line along the bottom. The cost is that vertical
/// position compares a series only against itself, which is why every series
/// prints its own min and max in its own colour rather than sharing an axis.
class RlChannelChart extends StatelessWidget {
  const RlChannelChart({
    required this.series,
    required this.progress,
    this.onScrub,
    super.key,
  });

  final List<RlChannelSeries> series;

  /// Playhead position, 0..1 across the lap.
  final double progress;

  /// Dragging anywhere on the plot scrubs, so the chart is a transport control
  /// as well as a picture — which is how it reads in every telemetry app a
  /// driver has already used.
  final ValueChanged<double>? onScrub;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        void scrubAt(Offset local) {
          final double usable =
              constraints.maxWidth - _ChannelChartPainter.gutter;
          if (usable <= 0) return;
          final double x = (local.dx - _ChannelChartPainter.gutter) / usable;
          onScrub?.call(x.clamp(0.0, 1.0));
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: onScrub == null
              ? null
              : (DragStartDetails d) => scrubAt(d.localPosition),
          onHorizontalDragUpdate: onScrub == null
              ? null
              : (DragUpdateDetails d) => scrubAt(d.localPosition),
          onTapDown: onScrub == null
              ? null
              : (TapDownDetails d) => scrubAt(d.localPosition),
          child: CustomPaint(
            size: Size.infinite,
            painter: _ChannelChartPainter(
              series: series,
              progress: progress,
              gridColor: palette.hairline,
              playheadColor: palette.accent,
              textDirection: Directionality.of(context),
            ),
          ),
        );
      },
    );
  }
}

class _ChannelChartPainter extends CustomPainter {
  const _ChannelChartPainter({
    required this.series,
    required this.progress,
    required this.gridColor,
    required this.playheadColor,
    required this.textDirection,
  });

  final List<RlChannelSeries> series;
  final double progress;
  final Color gridColor;
  final Color playheadColor;
  final ui.TextDirection textDirection;

  /// Left inset for the per-series min/max labels.
  static const double gutter = 44;
  static const double _padding = AppSpacing.sm;
  static const double _lineWidth = 1.6;
  static const double _labelSize = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final double plotLeft = gutter;
    final double plotWidth = size.width - gutter;
    final double plotTop = _padding;
    final double plotHeight = size.height - _padding * 2;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    canvas.drawLine(
      Offset(plotLeft, plotTop + plotHeight),
      Offset(size.width, plotTop + plotHeight),
      Paint()
        ..color = gridColor
        ..strokeWidth = 1,
    );

    int labelSlot = 0;
    for (final RlChannelSeries s in series) {
      if (!s.hasData || s.values.length < 2) continue;
      final (double min, double max) = _rangeOf(s.values);
      _drawSeries(
        canvas,
        s,
        min: min,
        max: max,
        left: plotLeft,
        top: plotTop,
        width: plotWidth,
        height: plotHeight,
      );
      _drawRangeLabels(
        canvas,
        s,
        min: min,
        max: max,
        slot: labelSlot++,
        top: plotTop,
        height: plotHeight,
      );
    }

    final double x = plotLeft + plotWidth * progress.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(x, plotTop),
      Offset(x, plotTop + plotHeight),
      Paint()
        ..color = playheadColor
        ..strokeWidth = 1.5,
    );
  }

  /// A series' own min and max, widened when they are equal.
  ///
  /// A channel that never moved — a stationary lap's speed, a coolant
  /// temperature that held — would otherwise divide by zero and paint nothing.
  /// A flat line through the middle is the honest picture of a constant.
  static (double, double) _rangeOf(List<double?> values) {
    double min = double.infinity;
    double max = double.negativeInfinity;
    for (final double? v in values) {
      if (v == null || v.isNaN || v.isInfinite) continue;
      if (v < min) min = v;
      if (v > max) max = v;
    }
    if (min == double.infinity) return (0, 1);
    if (min == max) return (min - 0.5, max + 0.5);
    return (min, max);
  }

  void _drawSeries(
    Canvas canvas,
    RlChannelSeries s, {
    required double min,
    required double max,
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    final double span = max - min;
    final Path path = Path();
    bool started = false;

    for (int i = 0; i < s.values.length; i++) {
      final double? value = s.values[i];
      if (value == null || value.isNaN || value.isInfinite) {
        // A gap breaks the line rather than jumping across it: joining two
        // readings either side of missing data would draw a slope nothing
        // measured.
        started = false;
        continue;
      }
      final double x = left + width * (i / (s.values.length - 1));
      final double y = top + height * (1 - (value - min) / span);
      if (started) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        started = true;
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = s.color
        ..strokeWidth = _lineWidth
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// The series' own top and bottom values, in its own colour — the legend, so
  /// the chart needs no separate key.
  void _drawRangeLabels(
    Canvas canvas,
    RlChannelSeries s, {
    required double min,
    required double max,
    required int slot,
    required double top,
    required double height,
  }) {
    final double offset = slot * (_labelSize + 3);
    _paintText(canvas, max.toStringAsFixed(s.decimals), s.color, top + offset);
    _paintText(
      canvas,
      min.toStringAsFixed(s.decimals),
      s.color,
      top + height - _labelSize - 4 - offset,
    );
  }

  void _paintText(Canvas canvas, String text, Color color, double y) {
    TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: _labelSize,
            fontFeatures: const <ui.FontFeature>[
              ui.FontFeature.tabularFigures(),
            ],
          ),
        ),
        textDirection: textDirection,
      )
      ..layout(maxWidth: gutter - 4)
      ..paint(canvas, Offset(2, y));
  }

  @override
  bool shouldRepaint(_ChannelChartPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      !identical(oldDelegate.series, series);
}
