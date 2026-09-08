import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/session_analysis.dart';

/// The friction circle: what the car actually reached in every direction.
///
/// The **envelope** is the subject and the scatter is context underneath it.
/// The envelope is what the Control score is computed from — the endpoint and
/// the scorer call the same function — so this picture and that number cannot
/// disagree, and a driver looking at an X-shaped plot is looking at the reason
/// their Control is low.
///
/// Scaled against `peak_g` rather than a fixed axis. A road car on street
/// tyres never reaches 1.5G, and a plot drawn to a constant would show every
/// such session as a dot in the middle of an empty square.
class GgPlot extends StatelessWidget {
  const GgPlot({
    required this.gg,
    required this.brakingLabel,
    required this.powerLabel,
    required this.leftLabel,
    required this.rightLabel,
    this.emptyFraction,
    super.key,
  });

  final ApiSessionGg gg;
  final String brakingLabel;
  final String powerLabel;
  final String leftLabel;
  final String rightLabel;

  /// Shades every wedge whose envelope falls below this fraction of the
  /// largest one.
  ///
  /// Null draws the envelope plainly, which is what the standalone analysis
  /// screen wants — there the plot is the whole subject. The Control drilldown
  /// passes a threshold because **the empty wedges are its coaching moment**:
  /// the scorer deliberately records a never-loaded direction as zero rather
  /// than skipping it, and without the shading that finding is invisible
  /// inside a shape the eye reads as merely lopsided.
  final double? emptyFraction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        size: Size.infinite,
        painter: _GgPainter(
          gg: gg,
          emptyFraction: emptyFraction,
          gridColor: palette.hairline,
          envelopeColor: palette.accent,
          emptyColor: palette.warning,
          scatterColor: palette.inkFaint,
          labelStyle: context.typography.labelSmall!.copyWith(
            color: palette.inkFaint,
          ),
          brakingLabel: brakingLabel,
          powerLabel: powerLabel,
          leftLabel: leftLabel,
          rightLabel: rightLabel,
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

class _GgPainter extends CustomPainter {
  const _GgPainter({
    required this.gg,
    required this.emptyFraction,
    required this.gridColor,
    required this.envelopeColor,
    required this.emptyColor,
    required this.scatterColor,
    required this.labelStyle,
    required this.brakingLabel,
    required this.powerLabel,
    required this.leftLabel,
    required this.rightLabel,
    required this.textDirection,
  });

  final ApiSessionGg gg;
  final double? emptyFraction;
  final Color gridColor;
  final Color envelopeColor;
  final Color emptyColor;
  final Color scatterColor;
  final TextStyle labelStyle;
  final String brakingLabel;
  final String powerLabel;
  final String leftLabel;
  final String rightLabel;
  final TextDirection textDirection;

  static const double _inset = AppSpacing.xl;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = math.min(size.width, size.height) / 2 - _inset;
    if (radius <= 0) return;

    final Offset centre = Offset(size.width / 2, size.height / 2);
    // Never zero: a session with no acceleration at all would otherwise divide
    // every point by nothing.
    final double scale = gg.peakG > 0 ? gg.peakG : 1;

    final Paint grid = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final double fraction in const <double>[0.5, 1.0]) {
      canvas.drawCircle(centre, radius * fraction, grid);
    }
    canvas
      ..drawLine(
        Offset(centre.dx - radius, centre.dy),
        Offset(centre.dx + radius, centre.dy),
        grid,
      )
      ..drawLine(
        Offset(centre.dx, centre.dy - radius),
        Offset(centre.dx, centre.dy + radius),
        grid,
      );

    // Screen convention: positive longitudinal (power) is up, positive
    // lateral (right-hand cornering) is right. Canvas y grows downward, so
    // longitudinal is negated exactly once, here.
    Offset place(double longG, double latG) => Offset(
      centre.dx + (latG / scale) * radius,
      centre.dy - (longG / scale) * radius,
    );

    for (final ApiGgPoint point in gg.points) {
      canvas.drawCircle(
        place(point.longG, point.latG),
        1.4,
        Paint()..color = scatterColor.withValues(alpha: 0.35),
      );
    }

    // The unused wedges, painted under the envelope and out to the full
    // radius, so what is *missing* from the shape has an area of its own
    // rather than being read as background.
    final List<ApiGgSector> sectors = gg.sectors;
    if (emptyFraction case final double threshold when sectors.length >= 3) {
      double peak = 0;
      for (final ApiGgSector sector in sectors) {
        if (sector.envelopeG > peak) peak = sector.envelopeG;
      }
      final double sweep = 2 * math.pi / sectors.length;
      final Paint shade = Paint()..color = emptyColor.withValues(alpha: 0.16);
      for (final ApiGgSector sector in sectors) {
        if (peak <= 0 || sector.envelopeG >= peak * threshold) continue;
        canvas.drawArc(
          Rect.fromCircle(center: centre, radius: radius),
          // `place` puts a sector at screen (sin a, −cos a) — straight up at
          // zero, turning toward the right — and `drawArc` measures from the
          // +x axis. A quarter-turn is the whole of the difference, and the
          // arc is centred on the sector rather than started at it.
          sector.angleRad - math.pi / 2 - sweep / 2,
          sweep,
          true,
          shade,
        );
      }
    }

    // The envelope, closed, over the scatter. `angle_rad` is measured from
    // pure acceleration toward pure right-hand cornering, which is exactly the
    // (long, lat) pair `place` already expects.
    if (sectors.length >= 3) {
      final Path envelope = Path();
      for (int i = 0; i < sectors.length; i++) {
        final ApiGgSector sector = sectors[i];
        final Offset at = place(
          sector.envelopeG * math.cos(sector.angleRad),
          sector.envelopeG * math.sin(sector.angleRad),
        );
        if (i == 0) {
          envelope.moveTo(at.dx, at.dy);
        } else {
          envelope.lineTo(at.dx, at.dy);
        }
      }
      envelope.close();

      canvas
        ..drawPath(
          envelope,
          Paint()..color = envelopeColor.withValues(alpha: 0.12),
        )
        ..drawPath(
          envelope,
          Paint()
            ..color = envelopeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round,
        );
    }

    _label(canvas, powerLabel, Offset(centre.dx, centre.dy - radius - 16));
    _label(canvas, brakingLabel, Offset(centre.dx, centre.dy + radius + 4));
    _label(canvas, rightLabel, Offset(centre.dx + radius + 4, centre.dy - 6));
    _label(canvas, leftLabel, Offset(centre.dx - radius - 4, centre.dy - 6));
  }

  void _label(Canvas canvas, String text, Offset at) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: textDirection,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, 0));
  }

  @override
  bool shouldRepaint(_GgPainter old) =>
      old.gg != gg || old.envelopeColor != envelopeColor;
}
