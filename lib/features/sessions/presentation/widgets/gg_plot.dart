import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/session_analysis.dart';

/// The friction circle: what the car actually reached in every direction.
///
/// The **envelope** is the whole subject. The scatter it used to be drawn over
/// said nothing the outline doesn't — the envelope is its hull — and 1500 dots
/// only made the shape harder to read.
///
/// Scaled to the envelope's own reach, on a ladder of labelled rings. A road
/// car on street tyres never sees 1.5G and a plot drawn to a constant would
/// show that session as a dot in an empty square; a plot drawn with no ladder
/// at all would leave a driver unable to say what any of it is worth.
class GgPlot extends StatelessWidget {
  const GgPlot({
    required this.gg,
    required this.brakingLabel,
    required this.powerLabel,
    required this.leftLabel,
    required this.rightLabel,
    required this.ringLabel,
    super.key,
  });

  /// The G ladder's candidate spacings, coarsest last. The first one that puts
  /// the outermost ring within a step of the envelope wins.
  static const List<double> _steps = <double>[0.05, 0.1, 0.25, 0.5, 1.0, 2.0];

  final ApiSessionGg gg;
  final String brakingLabel;
  final String powerLabel;
  final String leftLabel;
  final String rightLabel;

  /// Formats one ring's G figure — `strings.cornerGForce`.
  final String Function(String value) ringLabel;

  /// The rings, in G, outermost last.
  ///
  /// Taken from what is actually drawn, **not from `peak_g`**: that figure is
  /// the 95th percentile, so scaling to it puts the top of the envelope
  /// outside the circle and the plot reads as broken rather than as fast.
  static List<double> ringsFor(ApiSessionGg gg) {
    double extent = gg.peakG;
    for (final ApiGgSector sector in gg.sectors) {
      if (sector.envelopeG > extent) extent = sector.envelopeG;
    }
    if (!(extent > 0)) extent = 1;

    // Aim for three rings, then round the spacing up to a figure a driver can
    // read off — 0.25G, not 0.31G.
    final double wanted = extent / 3;
    final double step = _steps.firstWhere(
      (double candidate) => candidate >= wanted,
      orElse: () => _steps.last,
    );
    final int count = math.max(1, (extent / step).ceil());
    return <double>[for (int i = 1; i <= count; i++) i * step];
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<double> rings = ringsFor(gg);
    final int decimals = rings.first < 0.5 ? 2 : 1;

    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        size: Size.infinite,
        painter: _GgPainter(
          gg: gg,
          rings: rings,
          ringLabels: <String>[
            for (final double ring in rings)
              ringLabel(ring.toStringAsFixed(decimals)),
          ],
          gridColor: palette.hairline,
          envelopeColor: palette.accent,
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
    required this.rings,
    required this.ringLabels,
    required this.gridColor,
    required this.envelopeColor,
    required this.labelStyle,
    required this.brakingLabel,
    required this.powerLabel,
    required this.leftLabel,
    required this.rightLabel,
    required this.textDirection,
  });

  final ApiSessionGg gg;
  final List<double> rings;
  final List<String> ringLabels;
  final Color gridColor;
  final Color envelopeColor;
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
    if (radius <= 0 || rings.isEmpty) return;

    final Offset centre = Offset(size.width / 2, size.height / 2);
    final double scale = rings.last;

    final Paint grid = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final double ring in rings) {
      canvas.drawCircle(centre, radius * (ring / scale), grid);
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

    // The envelope, closed. `angle_rad` is measured from pure acceleration
    // toward pure right-hand cornering, which is exactly the (long, lat) pair
    // `place` already expects.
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

    // The ladder's figures, up the vertical axis and inside their own ring, so
    // they never crowd the axis captions sitting outside the circle.
    for (int i = 0; i < rings.length; i++) {
      _label(
        canvas,
        ringLabels[i],
        Offset(centre.dx + 4, centre.dy - radius * (rings[i] / scale) + 2),
        centred: false,
      );
    }

    _label(canvas, powerLabel, Offset(centre.dx, centre.dy - radius - 16));
    _label(canvas, brakingLabel, Offset(centre.dx, centre.dy + radius + 4));
    _label(canvas, rightLabel, Offset(centre.dx + radius + 4, centre.dy - 6));
    _label(canvas, leftLabel, Offset(centre.dx - radius - 4, centre.dy - 6));
  }

  void _label(Canvas canvas, String text, Offset at, {bool centred = true}) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: textDirection,
    )..layout();
    painter.paint(canvas, centred ? at - Offset(painter.width / 2, 0) : at);
  }

  @override
  bool shouldRepaint(_GgPainter old) =>
      old.gg != gg ||
      old.envelopeColor != envelopeColor ||
      !listEquals(old.ringLabels, ringLabels);
}
