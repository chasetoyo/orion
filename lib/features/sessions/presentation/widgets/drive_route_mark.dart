import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/track_projection.dart';

/// A free drive's route, for the summary hero.
///
/// Open, unlike a layout: a drive rarely ends where it began, so the start is
/// a ring and the end a filled dot rather than one start mark on a loop. The
/// line breaks at GPS dropouts instead of cutting a chord across them.
class DriveRouteMark extends StatelessWidget {
  const DriveRouteMark({
    required this.positions,
    required this.elapsedS,
    required this.maxGapS,
    super.key,
  });

  final List<GeoPoint> positions;
  final List<double> elapsedS;
  final double maxGapS;

  @override
  Widget build(BuildContext context) {
    final TrackProjection? projection = TrackProjection.forPoints(positions);
    if (projection == null || positions.length < 2) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = context.palette;
    return CustomPaint(
      size: Size.infinite,
      painter: _RoutePainter(
        points: <Offset>[
          for (final GeoPoint p in positions) projection.project(p),
        ],
        elapsedS: elapsedS,
        maxGapS: maxGapS,
        line: palette.accent,
        halo: palette.surfaceRaised,
        mark: palette.ink,
        background: palette.canvas,
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter({
    required this.points,
    required this.elapsedS,
    required this.maxGapS,
    required this.line,
    required this.halo,
    required this.mark,
    required this.background,
  });

  final List<Offset> points;
  final List<double> elapsedS;
  final double maxGapS;
  final Color line;
  final Color halo;
  final Color mark;
  final Color background;

  static const double _padding = 24;

  @override
  void paint(Canvas canvas, Size size) {
    // Fit the route's own bounds to the box rather than the projection's unit
    // square, so a long, flat drive uses the hero's full width.
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;
    for (final Offset p in points) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final double w = size.width - _padding * 2;
    final double h = size.height - _padding * 2;
    final double spanX = math.max(maxX - minX, 1e-9);
    final double spanY = math.max(maxY - minY, 1e-9);
    final double scale = math.min(w / spanX, h / spanY);
    if (scale <= 0) return;
    final Offset origin = Offset(
      (size.width - spanX * scale) / 2 - minX * scale,
      (size.height - spanY * scale) / 2 - minY * scale,
    );
    Offset at(Offset p) => origin + p * scale;

    final Path path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (int i = 1; i < points.length; i++) {
      final Offset p = at(points[i]);
      final bool gap =
          i < elapsedS.length && elapsedS[i] - elapsedS[i - 1] > maxGapS;
      gap ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas
      ..drawPath(path, stroke(halo, 14))
      ..drawPath(path, stroke(line, 2.5));

    final Offset start = at(points.first);
    final Offset end = at(points.last);
    canvas
      ..drawCircle(start, 5, Paint()..color = background)
      ..drawCircle(start, 5, stroke(mark, 2))
      ..drawCircle(end, 5, Paint()..color = mark);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.points != points || old.line != line || old.mark != mark;
}
