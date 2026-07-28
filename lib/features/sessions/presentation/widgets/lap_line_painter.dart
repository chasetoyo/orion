import 'package:flutter/material.dart';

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
  });

  /// Projected sample positions, normalised 0..1.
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

  static const double _padding = 28;
  static const double _lineWidth = 4;
  static const double _carRadius = 8;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final double side = size.shortestSide - _padding * 2;
    Offset toCanvas(Offset p) =>
        Offset(_padding + p.dx * side, _padding + p.dy * side);

    for (int i = 0; i < points.length - 1; i++) {
      final Color color = tones.isEmpty
          ? neutralColor
          : lineColorFor(
              tones[miniSectorIndexForPoint[i].clamp(0, tones.length - 1)],
            );
      canvas.drawLine(
        toCanvas(points[i]),
        toCanvas(points[i + 1]),
        Paint()
          ..color = color
          ..strokeWidth = _lineWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    final Offset car = toCanvas(_interpolatedPosition());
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
      oldDelegate.tones != tones;
}
