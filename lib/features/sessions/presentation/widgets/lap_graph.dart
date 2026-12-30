import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../application/lap_scale.dart';

/// A straight line between two columns of a [LapGraph], in time.
typedef LapGraphTrend = ({
  int fromIndex,
  double fromMs,
  int toIndex,
  double toMs,
});

/// Times as a small graph: a line, a dot for each lap, and a larger green dot
/// on the quickest. **Quicker is higher.**
///
/// For a card. It has no axis and takes no taps; the page behind the card has
/// both.
class LapGraph extends StatelessWidget {
  const LapGraph({
    required this.timesMs,
    required this.semanticLabel,
    this.height = 76,
    this.selected,
    this.bandMs,
    this.trend,
    this.spanMs,
    this.background,
    super.key,
  });

  /// One per lap, in order. A null keeps its column and draws nothing.
  final List<int?> timesMs;
  final String semanticLabel;
  final double height;

  /// A lap to pick out in the ink colour, by index.
  final int? selected;

  /// A shaded range, as low and high times.
  final (double, double)? bandMs;
  final LapGraphTrend? trend;

  /// How much time the full height stands for, so graphs side by side can
  /// share a scale. Fits the times when null.
  final double? spanMs;

  /// What the graph sits on, for the gap around each dot.
  final Color? background;

  /// The room above and below the plot, for the largest dot.
  static const double inset = 7;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _LapGraphPainter(
          timesMs: timesMs,
          selected: selected,
          scale: LapGraphScale.of(timesMs, bandMs: bandMs, spanMs: spanMs),
          bandMs: bandMs,
          trend: trend,
          palette: context.palette,
          background: background ?? context.palette.surface,
        ),
      ),
    );
  }
}

/// Where a time sits in a [LapGraph], for a caller labelling its edges.
@immutable
class LapGraphScale {
  const LapGraphScale({
    required this.fastestMs,
    required this.slowestMs,
    required this.footMs,
  });

  /// Null when there is nothing to plot.
  static LapGraphScale? of(
    List<int?> timesMs, {
    (double, double)? bandMs,
    double? spanMs,
  }) {
    final List<int> times = <int>[...timesMs.nonNulls];
    if (times.isEmpty) return null;
    double fastest = times.reduce(math.min).toDouble();
    double slowest = slowestInScale(times).toDouble();
    if (bandMs case (final double low, final double high)) {
      fastest = math.min(fastest, low);
      slowest = math.max(slowest, high);
    }
    if (spanMs != null) slowest = fastest + spanMs;
    // Laps to the same millisecond still need a height to sit in.
    slowest = math.max(slowest, fastest + 1);
    final bool pinned = times.any((int ms) => ms > slowest);
    return LapGraphScale(
      fastestMs: fastest,
      slowestMs: slowest,
      // A shared span is left alone, or the graphs would no longer share it.
      footMs: pinned && spanMs == null
          ? fastest + (slowest - fastest) / inScaleShare
          : slowest,
    );
  }

  final double fastestMs;
  final double slowestMs;

  /// The time at the bottom edge.
  final double footMs;

  bool isPinned(num ms) => ms > slowestMs;

  /// Anything slower than the scale rests on its foot.
  double y(double ms, double height) {
    final double t =
        ((isPinned(ms) ? footMs : ms) - fastestMs) / (footMs - fastestMs);
    return LapGraph.inset + t.clamp(0.0, 1.0) * (height - 2 * LapGraph.inset);
  }

  @override
  bool operator ==(Object other) =>
      other is LapGraphScale &&
      other.fastestMs == fastestMs &&
      other.slowestMs == slowestMs &&
      other.footMs == footMs;

  @override
  int get hashCode => Object.hash(fastestMs, slowestMs, footMs);
}

class _LapGraphPainter extends CustomPainter {
  const _LapGraphPainter({
    required this.timesMs,
    required this.selected,
    required this.scale,
    required this.bandMs,
    required this.trend,
    required this.palette,
    required this.background,
  });

  final List<int?> timesMs;
  final int? selected;
  final LapGraphScale? scale;
  final (double, double)? bandMs;
  final LapGraphTrend? trend;
  final AppPalette palette;
  final Color background;

  static const double _maxDot = 3;
  static const double _minDot = 1.5;
  static const double _bandRadius = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final LapGraphScale? s = scale;
    if (s == null) return;
    final int columns = timesMs.length;
    final double width = size.width - 2 * LapGraph.inset;
    double x(int i) => columns == 1
        ? size.width / 2
        : LapGraph.inset + i * width / (columns - 1);
    // One time has nothing to be higher or lower than.
    final bool alone = timesMs.nonNulls.length == 1 && bandMs == null;
    double y(double ms) => alone ? size.height / 2 : s.y(ms, size.height);

    if (bandMs case (final double low, final double high)) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          y(low),
          size.width,
          y(high),
          const Radius.circular(_bandRadius),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.2),
      );
    }

    if (trend case final LapGraphTrend t) {
      final Offset from = Offset(x(t.fromIndex), y(t.fromMs));
      final Offset to = Offset(x(t.toIndex), y(t.toMs));
      paintDottedLine(canvas, from, to, palette.inkMuted);
    }

    final List<(int, Offset)> dots = <(int, Offset)>[
      for (int i = 0; i < columns; i++)
        if (timesMs[i] case final int ms) (i, Offset(x(i), y(ms.toDouble()))),
    ];
    // Past a pinned lap rather than down to it: that drop would be most of the
    // graph, and no scale it could be read against.
    canvas.drawPath(
      Path()..addPolygon(<Offset>[
        for (final (int i, Offset at) in dots)
          if (!s.isPinned(timesMs[i]!)) at,
      ], false),
      Paint()
        ..color = palette.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Shrinks with the columns, so a long session stays separate dots.
    final double radius = columns < 2
        ? _maxDot
        : (width / (columns - 1) * 0.3).clamp(_minDot, _maxDot);
    void dot(Offset at, double r, Color color) => canvas
      ..drawCircle(at, r + 2, Paint()..color = background)
      ..drawCircle(at, r, Paint()..color = color);

    final int best = _best;
    for (final (int i, Offset at) in dots) {
      if (i != best && i != selected) {
        dot(
          at,
          radius,
          s.isPinned(timesMs[i]!) ? palette.inkMuted : palette.accent,
        );
      }
    }
    // Last, so no neighbour covers them.
    for (final (int i, Offset at) in dots) {
      if (i == selected && i != best) dot(at, _maxDot + 2, palette.ink);
      if (i == best) dot(at, _maxDot + 2, palette.success);
    }
  }

  int get _best {
    int best = -1;
    for (int i = 0; i < timesMs.length; i++) {
      final int? ms = timesMs[i];
      if (ms != null && (best < 0 || ms < timesMs[best]!)) best = i;
    }
    return best;
  }

  @override
  bool shouldRepaint(_LapGraphPainter old) =>
      !listEquals(old.timesMs, timesMs) ||
      old.selected != selected ||
      old.scale != scale ||
      old.bandMs != bandMs ||
      old.trend != trend ||
      old.palette != palette ||
      old.background != background;
}

/// Round dots from [from] to [to]: how every lap graph draws a line that was
/// worked out rather than driven.
void paintDottedLine(Canvas canvas, Offset from, Offset to, Color color) {
  final double length = (to - from).distance;
  if (length <= 0) return;
  final Paint paint = Paint()..color = color;
  for (double at = 0; at <= length; at += 6) {
    canvas.drawCircle(Offset.lerp(from, to, at / length)!, 1, paint);
  }
}
