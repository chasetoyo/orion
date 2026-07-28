import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// A custom-painted three-axis radar for performance, consistency and
/// handling — the three scores Perseus actually computes. The screenshot
/// this was designed against has a fourth "stability" dial; that field
/// doesn't exist in the API and isn't invented here.
class RatingRadar extends StatelessWidget {
  const RatingRadar({
    required this.performance,
    required this.consistency,
    required this.handling,
    required this.performanceLabel,
    required this.consistencyLabel,
    required this.handlingLabel,
    this.size = 220,
    super.key,
  });

  /// Each 0–10. Values outside that range are clamped rather than distorting
  /// the shape.
  final double performance;
  final double consistency;
  final double handling;

  final String performanceLabel;
  final String consistencyLabel;
  final String handlingLabel;

  final double size;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<double> values = <double>[performance, consistency, handling];
    final List<String> labels = <String>[
      performanceLabel,
      consistencyLabel,
      handlingLabel,
    ];

    return SizedBox(
      width: size,
      // Extra headroom for the axis labels, which sit outside the plotted
      // shape rather than overlapping it.
      height: size * 1.2,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: <Widget>[
          SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              size: Size.square(size),
              painter: _RadarPainter(
                values: values,
                accent: palette.accent,
                hairline: palette.hairline,
              ),
            ),
          ),
          for (int i = 0; i < 3; i++)
            _AxisLabel(index: i, label: labels[i], boxSize: size),
        ],
      ),
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel({
    required this.index,
    required this.label,
    required this.boxSize,
  });

  final int index;
  final String label;
  final double boxSize;

  @override
  Widget build(BuildContext context) {
    final double angle = _RadarPainter.angleFor(index);
    // Just past the outer ring, so the label reads as attached to its axis
    // without touching the shape.
    const double labelFraction = 0.58;
    final Offset offset = Offset(
      math.cos(angle) * boxSize * labelFraction,
      math.sin(angle) * boxSize * labelFraction,
    );

    return Positioned(
      left: boxSize / 2 + offset.dx,
      top: boxSize / 2 + offset.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: context.typography.labelMedium?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({
    required this.values,
    required this.accent,
    required this.hairline,
  });

  final List<double> values;
  final Color accent;
  final Color hairline;

  static const double _maxValue = 10;

  /// Top, then clockwise — matches a compass, and keeps the reading order
  /// (performance, consistency, handling) visually stable top-to-bottom.
  static double angleFor(int index) => -math.pi / 2 + index * (2 * math.pi / 3);

  static Offset _pointAt(
    int index,
    double value,
    Offset center,
    double radius,
  ) {
    final double angle = angleFor(index);
    final double r = radius * (value.clamp(0, _maxValue) / _maxValue);
    return center + Offset(r * math.cos(angle), r * math.sin(angle));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 * 0.82;

    final Paint gridPaint = Paint()
      ..color = hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final double fraction in const <double>[0.5, 1.0]) {
      final Path ring = Path();
      for (int i = 0; i < 3; i++) {
        final Offset p = _pointAt(i, _maxValue * fraction, center, radius);
        if (i == 0) {
          ring.moveTo(p.dx, p.dy);
        } else {
          ring.lineTo(p.dx, p.dy);
        }
      }
      ring.close();
      canvas.drawPath(ring, gridPaint);
    }

    for (int i = 0; i < 3; i++) {
      canvas.drawLine(
        center,
        _pointAt(i, _maxValue, center, radius),
        gridPaint,
      );
    }

    final Path dataPath = Path();
    for (int i = 0; i < 3; i++) {
      final Offset p = _pointAt(i, values[i], center, radius);
      if (i == 0) {
        dataPath.moveTo(p.dx, p.dy);
      } else {
        dataPath.lineTo(p.dx, p.dy);
      }
    }
    dataPath.close();

    canvas
      ..drawPath(
        dataPath,
        Paint()
          ..color = accent.withValues(alpha: 0.16)
          ..style = PaintingStyle.fill,
      )
      ..drawPath(
        dataPath,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );

    final Paint dotPaint = Paint()..color = accent;
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(_pointAt(i, values[i], center, radius), 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      oldDelegate.accent != accent ||
      oldDelegate.hairline != hairline;
}
