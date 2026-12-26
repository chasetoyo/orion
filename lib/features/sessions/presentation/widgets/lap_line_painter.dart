import 'package:material_ui/material_ui.dart';

import '../../application/lap_analysis.dart';

/// Draws one lap's racing line, one colour per mini-sector, plus the live
/// playback position.
///
/// Deliberately paints only the line the samples themselves describe — no
/// static track outline underneath. Drawing the config's own layout would
/// need a track-config lookup by id, a capability `TrackStore` doesn't have
/// yet; the same scope line `sessionOptimalLapProvider` already drew around
/// `split_lines`. The line reads fine on its own without it.
class LapLinePainter extends CustomPainter {
  const LapLinePainter({
    required this.points,
    required this.relativeElapsedS,
    required this.miniSectorIndexForPoint,
    required this.tones,
    required this.liveElapsedS,
    required this.lineColorFor,
    required this.neutralColor,
    required this.carColor,
    this.pointColors,
    this.casing,
    this.closed = false,
    this.widenSlower = false,
    this.maxGapS,
  });

  /// Points further apart in time than this are a GPS dropout, and no line is
  /// drawn between them. Null draws every segment, as a lap always has.
  final double? maxGapS;

  /// Whether the lap came back to its start line. A closed lap's last sample
  /// sits on the far side of the line from its first, so the chord between
  /// them is the stretch the line itself crosses; without it the loop shows a
  /// gap exactly there. An open in-lap has no such chord to draw.
  final bool closed;

  /// Draws slower mini-sectors thicker, so they stand out without colour.
  final bool widenSlower;

  /// Sample positions in screen space, placed by the map's camera.
  final List<Offset> points;

  /// Seconds since the start of this lap, one per [points] entry.
  final List<double> relativeElapsedS;

  /// Which of [MiniSectorTone]'s mini-sectors each point falls in.
  final List<int> miniSectorIndexForPoint;

  /// Empty when there's nothing yet to compare this lap against — every
  /// segment then draws [neutralColor] instead.
  final List<MiniSectorTone> tones;

  final double liveElapsedS;
  final Color Function(MiniSectorTone tone) lineColorFor;
  final Color neutralColor;
  final Color carColor;

  /// One colour per point, overriding the mini-sector tones when a channel is
  /// painting the line.
  ///
  /// Kept as an override rather than replacing the tone path, because the two
  /// answer different questions — where you gained time, versus what the car
  /// was doing — and a driver should be able to go back to the first.
  final List<Color>? pointColors;

  /// A thin edge under the line, so it holds up over satellite imagery. Null
  /// draws none.
  final Color? casing;

  static const double _lineWidth = 2.5;
  static const double _wideLineWidth = 5;
  static const double _casingWidth = 1;
  static const double _carRadius = 8;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    // The closing chord, when there is one, takes the last point's colour.
    final int segments = closed ? points.length : points.length - 1;
    if (casing case final Color edge) {
      _paintSegments(canvas, segments, edge);
    }
    _paintSegments(canvas, segments, null);

    final Offset car = _interpolatedPosition();
    canvas
      ..drawCircle(car, _carRadius, Paint()..color = carColor)
      ..drawCircle(
        car,
        _carRadius,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  /// Every segment in its own colour, or all of them in [edge] and wider.
  void _paintSegments(Canvas canvas, int segments, Color? edge) {
    final List<Color>? overrides = pointColors;
    final double? gap = maxGapS;
    for (int i = 0; i < segments; i++) {
      if (gap != null &&
          i + 1 < relativeElapsedS.length &&
          relativeElapsedS[i + 1] - relativeElapsedS[i] > gap) {
        continue;
      }
      final Color color;
      double width = _lineWidth;
      if (overrides != null && i < overrides.length) {
        color = overrides[i];
      } else if (tones.isEmpty) {
        color = neutralColor;
      } else {
        final MiniSectorTone tone =
            tones[miniSectorIndexForPoint[i].clamp(0, tones.length - 1)];
        color = lineColorFor(tone);
        if (widenSlower && tone == MiniSectorTone.slower) {
          width = _wideLineWidth;
        }
      }
      canvas.drawLine(
        points[i],
        points[(i + 1) % points.length],
        Paint()
          ..color = edge ?? color
          ..strokeWidth = edge == null ? width : width + _casingWidth * 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  Offset _interpolatedPosition() {
    final (int index, double fraction) = LapAnalysis.bracketFor(
      relativeElapsedS,
      liveElapsedS,
    );
    return Offset.lerp(points[index], points[index + 1], fraction)!;
  }

  @override
  bool shouldRepaint(LapLinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.liveElapsedS != liveElapsedS ||
      oldDelegate.tones != tones ||
      oldDelegate.casing != casing ||
      oldDelegate.closed != closed ||
      oldDelegate.widenSlower != widenSlower ||
      oldDelegate.maxGapS != maxGapS ||
      !identical(oldDelegate.pointColors, pointColors);
}
