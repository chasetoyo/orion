import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/track_projection.dart';

/// A free drive's route, for the summary hero or, [compact], a list row.
///
/// Open, unlike a layout: a drive rarely ends where it began, so the start is
/// a ring and the end a filled dot rather than one start mark on a loop. The
/// line breaks at GPS dropouts instead of cutting a chord across them.
class DriveRouteMark extends StatelessWidget {
  const DriveRouteMark({
    required this.positions,
    required this.elapsedS,
    required this.maxGapS,
    this.compact = false,
    this.padding,
    this.spotIndex,
    super.key,
  });

  /// Just the line, in the quiet ink and weight a row's layout outline has.
  final bool compact;

  /// Space kept clear around the route.
  final double? padding;

  /// A point to pick out, by index. Its dot takes the place of the end marks.
  final int? spotIndex;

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
      painter: DriveRoutePainter(
        points: <Offset>[
          for (final GeoPoint p in positions) projection.project(p),
        ],
        minSpan: _minRouteM / _metresPerDegree / projection.scale,
        elapsedS: elapsedS,
        maxGapS: maxGapS,
        padding: padding ?? (compact ? AppSpacing.xs : AppSpacing.xl),
        halo: null,
        line: compact ? palette.inkMuted : palette.accent,
        lineWidth: compact ? 2.6 : 4,
        spotIndex: spotIndex,
        spot: palette.accent,
        mark: compact ? null : palette.ink,
        background: palette.canvas,
      ),
    );
  }
}

/// The least ground the box covers, so a parked car's GPS wander stays a spot
/// instead of being blown up into a route.
const double _minRouteM = 50;

/// Of latitude, which is the unit [TrackProjection.scale] is in.
const double _metresPerDegree = 111320;

/// A drive's route fitted to its box: halo, line, start ring and end dot.
///
/// The replay adds to it: [pointColors] paints the route by a channel, and a
/// car at [carIndex] + [carFraction], with the line driven so far in [car]
/// when nothing paints it.
class DriveRoutePainter extends CustomPainter {
  const DriveRoutePainter({
    required this.points,
    required this.elapsedS,
    required this.maxGapS,
    required this.padding,
    required this.halo,
    required this.line,
    required this.lineWidth,
    required this.mark,
    required this.background,
    this.pointColors,
    this.carIndex,
    this.carFraction = 0,
    this.car,
    this.fit = true,
    this.minSpan = 1e-9,
    this.haloWidth = 14,
    this.spotIndex,
    this.spot,
  });

  /// One point to pick out in [spot].
  final int? spotIndex;
  final Color? spot;

  /// The least extent, in the units of [points], to fit to the box.
  final double minSpan;

  /// False when [points] are already screen positions, as over a map tile
  /// layer, so the route sits on the ground rather than filling the box.
  final bool fit;

  final List<Offset> points;
  final List<double> elapsedS;
  final double maxGapS;
  final double padding;

  /// The wide band under the line. Null draws none.
  final Color? halo;
  final double haloWidth;
  final Color line;
  final double lineWidth;

  /// The start ring and end dot. Null draws neither.
  final Color? mark;
  final Color background;
  final List<Color>? pointColors;
  final int? carIndex;
  final double carFraction;
  final Color? car;

  bool _gapBefore(int i) =>
      i < elapsedS.length && elapsedS[i] - elapsedS[i - 1] > maxGapS;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final Offset Function(Offset p)? at = fit ? fitTo(size) : (Offset p) => p;
    if (at != null) _paintAt(canvas, at);
  }

  /// Fits the route's own bounds to the box rather than the projection's unit
  /// square, so a long, flat drive uses the box's full width. Null when the
  /// box has no room inside its padding.
  @visibleForTesting
  Offset Function(Offset p)? fitTo(Size size) {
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
    final double w = size.width - padding * 2;
    final double h = size.height - padding * 2;
    final double spanX = maxX - minX;
    final double spanY = maxY - minY;
    final double scale = math.min(
      w / math.max(spanX, minSpan),
      h / math.max(spanY, minSpan),
    );
    if (scale <= 0) return null;
    final Offset origin = Offset(
      (size.width - spanX * scale) / 2 - minX * scale,
      (size.height - spanY * scale) / 2 - minY * scale,
    );
    return (Offset p) => origin + p * scale;
  }

  void _paintAt(Canvas canvas, Offset Function(Offset p) at) {
    Path pathTo(int last, [Offset? end]) {
      final Path path = Path()
        ..moveTo(at(points.first).dx, at(points.first).dy);
      for (int i = 1; i <= last; i++) {
        final Offset p = at(points[i]);
        _gapBefore(i) ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      if (end != null) path.lineTo(end.dx, end.dy);
      return path;
    }

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Path route = pathTo(points.length - 1);
    if (halo case final Color band) {
      canvas.drawPath(route, stroke(band, haloWidth));
    }
    canvas.drawPath(route, stroke(line, lineWidth));

    final List<Color>? colors = pointColors;
    if (colors != null && colors.length == points.length) {
      for (int i = 1; i < points.length; i++) {
        if (_gapBefore(i)) continue;
        canvas.drawLine(
          at(points[i - 1]),
          at(points[i]),
          stroke(colors[i - 1], lineWidth),
        );
      }
    }

    final int? index = carIndex;
    Offset? carAt;
    if (index != null) {
      final int next = math.min(index + 1, points.length - 1);
      carAt = Offset.lerp(at(points[index]), at(points[next]), carFraction);
      if (colors == null && car != null) {
        canvas.drawPath(pathTo(index, carAt), stroke(car!, lineWidth));
      }
    }

    if (mark case final Color ink) {
      final Offset start = at(points.first);
      canvas
        ..drawCircle(start, 5, Paint()..color = background)
        ..drawCircle(start, 5, stroke(ink, 2))
        ..drawCircle(at(points.last), 5, Paint()..color = ink);
    }

    if ((spotIndex, spot) case (
      final int i,
      final Color color,
    ) when i < points.length) {
      canvas
        ..drawCircle(at(points[i]), 7.5, Paint()..color = background)
        ..drawCircle(at(points[i]), 5.5, Paint()..color = color);
    }

    if (carAt != null && car != null) {
      canvas
        ..drawCircle(carAt, 14, Paint()..color = car!.withValues(alpha: 0.22))
        ..drawCircle(carAt, 7, Paint()..color = car!)
        ..drawCircle(carAt, 7, stroke(background, 2.5));
    }
  }

  @override
  bool shouldRepaint(DriveRoutePainter old) =>
      old.points != points ||
      old.minSpan != minSpan ||
      old.line != line ||
      old.lineWidth != lineWidth ||
      old.haloWidth != haloWidth ||
      old.mark != mark ||
      old.pointColors != pointColors ||
      old.carIndex != carIndex ||
      old.carFraction != carFraction ||
      old.fit != fit ||
      old.spotIndex != spotIndex ||
      old.spot != spot;
}
