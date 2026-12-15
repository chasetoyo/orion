import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
    super.key,
  });

  final ApiSessionGg gg;
  final String brakingLabel;
  final String powerLabel;
  final String leftLabel;
  final String rightLabel;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        size: Size.infinite,
        painter: _GgPainter(
          gg: gg,
          gridColor: palette.hairline,
          envelopeColor: palette.accent,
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
    required this.gridColor,
    required this.envelopeColor,
    required this.scatterColor,
    required this.labelStyle,
    required this.brakingLabel,
    required this.powerLabel,
    required this.leftLabel,
    required this.rightLabel,
    required this.textDirection,
  });

  final ApiSessionGg gg;
  final Color gridColor;
  final Color envelopeColor;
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

    // The envelope, closed, over the scatter. `angle_rad` is measured from
    // pure acceleration toward pure right-hand cornering, which is exactly the
    // (long, lat) pair `place` already expects.
    final List<ApiGgSector> sectors = gg.sectors;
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
