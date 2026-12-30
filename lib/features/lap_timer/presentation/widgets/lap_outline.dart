import 'dart:math' as math;
import 'dart:ui' show PathMetric, Tangent;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/web_mercator.dart';
import '../../application/lap_progress.dart';

/// The track, filling in behind the car as the lap goes round.
class LapOutline extends StatelessWidget {
  const LapOutline({
    required this.progress,
    required this.ink,
    required this.ground,
    required this.isTiming,
    super.key,
  });

  final LapProgress progress;
  final Color ink;

  /// What it is painted on, to part the car from the line under it.
  final Color ground;

  /// False on the out lap, which fills nothing and points at the start line.
  final bool isTiming;

  @override
  Widget build(BuildContext context) {
    final ({double start, double? at, double travelled}) shares =
        progress.shares;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _LapOutlinePainter(
          points: progress.trace.points,
          closed: progress.trace.closed,
          start: shares.start,
          at: shares.at,
          travelled: isTiming ? shares.travelled : 0,
          marksStart: !isTiming,
          ink: ink,
          ground: ground,
        ),
      ),
    );
  }
}

class _LapOutlinePainter extends CustomPainter {
  const _LapOutlinePainter({
    required this.points,
    required this.closed,
    required this.start,
    required this.at,
    required this.travelled,
    required this.marksStart,
    required this.ink,
    required this.ground,
  });

  final List<GeoPoint> points;
  final bool closed;

  /// Shares of the whole outline.
  final double start;
  final double? at;
  final double travelled;

  final bool marksStart;
  final Color ink;
  final Color ground;

  static const double _stroke = 7;
  static const double _car = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final PathMetric? metric = _outline(size).computeMetrics().firstOrNull;
    if (metric == null) return;

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      metric.extractPath(0, metric.length),
      line..color = ink.withValues(alpha: 0.35),
    );

    final double from = (travelled < 0 ? start + travelled : start) % 1;
    final double to = from + travelled.abs();
    if (travelled != 0) {
      final Path done = metric.extractPath(
        from * metric.length,
        math.min(to, 1) * metric.length,
      );
      // Round past the point the drawing happens to begin at.
      if (to > 1) {
        done.addPath(
          metric.extractPath(0, (to - 1) * metric.length),
          Offset.zero,
        );
      }
      canvas.drawPath(done, line..color = ink);
    }

    if (marksStart) {
      if (metric.getTangentForOffset(start * metric.length)
          case final Tangent tangent) {
        final Offset across =
            Offset(-tangent.vector.dy, tangent.vector.dx) * _stroke * 2;
        canvas.drawLine(
          tangent.position - across,
          tangent.position + across,
          Paint()
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..color = ink,
        );
      }
    }

    if (at case final double share) {
      final Offset? car = metric
          .getTangentForOffset(share * metric.length)
          ?.position;
      if (car != null) {
        canvas
          ..drawCircle(car, _car + 4, Paint()..color = ground)
          ..drawCircle(car, _car, Paint()..color = ink);
      }
    }
  }

  /// The outline fitted to the box, north up like every other drawing of it.
  Path _outline(Size size) {
    // Any zoom will do, since the result is scaled to fit.
    final List<Offset> flat = <Offset>[
      for (final GeoPoint point in points) WebMercator.project(point, 20),
    ];
    double left = double.infinity;
    double top = double.infinity;
    double right = -double.infinity;
    double bottom = -double.infinity;
    for (final Offset point in flat) {
      left = math.min(left, point.dx);
      right = math.max(right, point.dx);
      top = math.min(top, point.dy);
      bottom = math.max(bottom, point.dy);
    }
    final Rect shape = Rect.fromLTRB(left, top, right, bottom);
    final Rect box = (Offset.zero & size).deflate(AppSpacing.lg);
    final double scale = math.min(
      box.width / math.max(shape.width, 1e-6),
      box.height / math.max(shape.height, 1e-6),
    );
    return Path()..addPolygon(<Offset>[
      for (final Offset point in flat)
        box.center + (point - shape.center) * scale,
    ], closed);
  }

  @override
  bool shouldRepaint(_LapOutlinePainter old) =>
      !identical(old.points, points) ||
      old.start != start ||
      old.at != at ||
      old.travelled != travelled ||
      old.marksStart != marksStart ||
      old.ink != ink ||
      old.ground != ground;
}
