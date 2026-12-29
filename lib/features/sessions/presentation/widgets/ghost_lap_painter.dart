import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The compared lap's line and car, in its own colour. The car is hollow, so
/// the two are told apart by form as well.
class GhostLapPainter extends CustomPainter {
  const GhostLapPainter({
    required this.points,
    required this.car,
    required this.ink,
    required this.fill,
    required this.casing,
  });

  /// In screen space, like [car].
  final List<Offset> points;
  final Offset car;
  final Color ink;
  final Color fill;

  /// An edge under the line for satellite imagery. Null draws none.
  final Color? casing;

  static const double _lineWidth = 2.5;
  static const double _carRadius = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final Path line = Path()..addPolygon(points, true);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round;

    if (casing case final Color edge) {
      canvas.drawPath(line, stroke(edge, _lineWidth + 2));
    }
    canvas
      ..drawPath(line, stroke(ink, _lineWidth))
      ..drawCircle(car, _carRadius, Paint()..color = fill)
      ..drawCircle(car, _carRadius, stroke(ink, 2.5));
  }

  @override
  bool shouldRepaint(GhostLapPainter old) =>
      old.car != car ||
      old.ink != ink ||
      old.casing != casing ||
      !listEquals(old.points, points);
}
