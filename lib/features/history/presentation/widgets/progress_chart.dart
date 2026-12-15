import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/driver_history.dart';

/// Best lap per session, oldest to newest.
///
/// **The y axis is inverted**: a quicker lap is a smaller number and belongs
/// higher up, so the line rises as the driver improves. Getting this backwards
/// would draw progress as decline, which is the one thing this chart must not
/// do.
///
/// Points are evenly spaced by session rather than by date. Sessions arrive in
/// clusters — three in one weekend, then nothing for two months — and a true
/// time axis would squash a track day into a single tick and hand the empty
/// months most of the width.
class ProgressChart extends StatelessWidget {
  const ProgressChart({required this.progress, super.key});

  final ApiProgress progress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return CustomPaint(
      size: Size.infinite,
      painter: _ProgressPainter(
        points: progress.points,
        bestMs: progress.personalBestMs,
        lineColor: palette.accent,
        pointColor: palette.accent,
        bestColor: palette.best,
        gridColor: palette.hairline,
      ),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  const _ProgressPainter({
    required this.points,
    required this.bestMs,
    required this.lineColor,
    required this.pointColor,
    required this.bestColor,
    required this.gridColor,
  });

  final List<ApiProgressPoint> points;
  final int? bestMs;
  final Color lineColor;
  final Color pointColor;
  final Color bestColor;
  final Color gridColor;

  static const double _inset = AppSpacing.md;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    int slowest = points.first.bestLapMs;
    int quickest = points.first.bestLapMs;
    for (final ApiProgressPoint point in points) {
      if (point.bestLapMs > slowest) slowest = point.bestLapMs;
      if (point.bestLapMs < quickest) quickest = point.bestLapMs;
    }
    // A single session, or several identical times, would otherwise divide by
    // zero. A flat line down the middle is the honest picture of "no change".
    final double span = (slowest - quickest).toDouble();

    final double left = _inset;
    final double right = size.width - _inset;
    final double top = _inset;
    final double bottom = size.height - _inset;
    final double width = right - left;
    final double height = bottom - top;
    if (width <= 0 || height <= 0) return;

    double xAt(int index) => points.length == 1
        ? left + width / 2
        : left + index / (points.length - 1) * width;
    // Inverted: quickest at the top.
    double yAt(int ms) =>
        span <= 0 ? top + height / 2 : bottom - (slowest - ms) / span * height;

    canvas
      ..drawLine(
        Offset(left, bottom),
        Offset(right, bottom),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      )
      ..drawLine(
        Offset(left, top),
        Offset(right, top),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      );

    final Path line = Path()..moveTo(xAt(0), yAt(points.first.bestLapMs));
    for (int i = 1; i < points.length; i++) {
      line.lineTo(xAt(i), yAt(points[i].bestLapMs));
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (int i = 0; i < points.length; i++) {
      final bool isBest = points[i].bestLapMs == bestMs;
      canvas.drawCircle(
        Offset(xAt(i), yAt(points[i].bestLapMs)),
        isBest ? 5 : 3.5,
        Paint()..color = isBest ? bestColor : pointColor,
      );
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.points != points ||
      old.bestMs != bestMs ||
      old.lineColor != lineColor;
}
