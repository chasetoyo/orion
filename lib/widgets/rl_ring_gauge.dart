import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// A progress ring — a hairline track with an arc drawn over it for [value].
///
/// Full by default: a complete circle, arc starting at the top and running
/// clockwise. [RlRingGauge.half] draws only the bottom semicircle instead,
/// flat edge up, arc running left to right through the bottom — a dial
/// rather than a loop. Passing `flipped: true` turns that into a dome: flat
/// edge down, arc rising through the top, the two ends resting at the box's
/// bottom corners — the shape a single headline figure reads best in.
/// Nothing here knows about scores — callers pick the colour and decide what
/// a null value maps to.
class RlRingGauge extends StatelessWidget {
  const RlRingGauge({
    required this.value,
    this.size = 48,
    this.strokeWidth = 6,
    this.color,
    super.key,
  }) : half = false,
       flipped = false;

  const RlRingGauge.half({
    required this.value,
    this.size = 48,
    this.strokeWidth = 6,
    this.color,
    this.flipped = false,
    super.key,
  }) : half = true;

  /// 0–1. Clamped rather than distorting the arc.
  final double value;

  final double size;
  final double strokeWidth;
  final bool half;

  /// Half gauge only: draws a dome (flat edge down) instead of a bowl (flat
  /// edge up).
  final bool flipped;

  /// Defaults to the palette accent.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    // A half gauge's box is only as tall as the semicircle it draws — there
    // is nothing above the flat edge to leave room for.
    final double height = half ? size / 2 + strokeWidth / 2 : size;

    return SizedBox(
      width: size,
      height: height,
      child: CustomPaint(
        size: Size(size, height),
        painter: _RingPainter(
          value: value.clamp(0.0, 1.0),
          color: color ?? palette.accent,
          trackColor: palette.hairline,
          strokeWidth: strokeWidth,
          half: half,
          flipped: flipped,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
    required this.half,
    required this.flipped,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final double strokeWidth;
  final bool half;
  final bool flipped;

  static const double _fullStart = -math.pi / 2;
  static const double _halfStart = math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = (size.width - strokeWidth) / 2;
    // A bowl centres its circle at the top of the box, so the semicircle
    // hangs below the flat edge. A dome centres it at the bottom instead, so
    // the semicircle rises above — the two ends land on the flat edge either
    // way. A full gauge centres on the box as usual.
    final Offset origin = half
        ? Offset(
            size.width / 2,
            flipped ? size.height - strokeWidth / 2 : strokeWidth / 2,
          )
        : size.center(Offset.zero);
    final Rect ring = Rect.fromCircle(center: origin, radius: radius);
    final double start = half ? _halfStart : _fullStart;
    // Both halves begin at the left-hand end and read left to right, so the
    // sweep has to run through the half of the circle that lies *inside* the
    // box: clockwise over a dome's origin, anticlockwise under a bowl's.
    // Flipping either sign draws the same semicircle on the far side of the
    // origin, which is entirely outside the box the widget reserved for it.
    final double fullSweep = half
        ? (flipped ? math.pi : -math.pi)
        : 2 * math.pi;

    canvas.drawArc(
      ring,
      start,
      fullSweep,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = half ? StrokeCap.round : StrokeCap.butt,
    );

    if (value <= 0) return;

    canvas.drawArc(
      ring,
      start,
      fullSweep * value,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      value != oldDelegate.value ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor ||
      strokeWidth != oldDelegate.strokeWidth ||
      half != oldDelegate.half ||
      flipped != oldDelegate.flipped;
}
