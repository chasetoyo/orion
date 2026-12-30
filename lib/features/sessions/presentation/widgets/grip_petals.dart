import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/grip_directions.dart';

/// The grip wheel at the size of a card: the most g reached in each of eight
/// directions, with no labels and nothing to tap. The full one is `GgPlot`.
class GripPetals extends StatelessWidget {
  const GripPetals({required this.gg, this.peakG, this.size = 76, super.key});

  final ApiSessionGg gg;

  /// Overrides the response's own peak, for a screen already showing the
  /// summary's figure.
  final double? peakG;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? peak = peakG ?? gg.measuredPeakG;
    return Semantics(
      image: true,
      label: peak == null
          ? context.strings.scoreGgDiagramLabelNoPeak
          : context.strings.scoreGgDiagramLabel(peak.toStringAsFixed(2)),
      child: CustomPaint(
        size: Size.square(size),
        painter: GripWheelPainter(
          reached: gripByDirection(gg.sectors),
          peakG: peak,
          palette: palette,
          background: palette.surface,
          restingAlpha: 0.75,
          gap: 1.5,
        ),
      ),
    );
  }
}

/// Eight wedges against rings at half of the peak and the peak. Shared by the
/// small wheel and the full one, so they can't show two shapes.
class GripWheelPainter extends CustomPainter {
  const GripWheelPainter({
    required this.reached,
    required this.peakG,
    required this.palette,
    required this.background,
    this.selected,
    required this.restingAlpha,
    this.gap = 2,
    this.inset = 1,
  });

  /// Indexed by [GripDirection].
  final List<double> reached;
  final double? peakG;
  final AppPalette palette;

  /// What the wheel sits on, for the gaps between wedges.
  final Color background;
  final GripDirection? selected;

  /// A wedge that isn't the selected one.
  final double restingAlpha;
  final double gap;

  /// Between the rim and the edge of the box.
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.shortestSide / 2 - inset;
    final double reach = math.max(peakG ?? 0, reached.reduce(math.max));
    if (radius <= 0 || reach <= 0) return;
    final Offset centre = size.center(Offset.zero);
    final double perG = radius / reach;

    // Behind the wedge, so a direction with no wedge still shows as chosen.
    if (selected case final GripDirection direction) {
      canvas.drawPath(
        _wedge(centre, radius, direction),
        Paint()..color = palette.quietFill,
      );
    }

    // Half of the peak and the peak: enough to judge a wedge by eye.
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = palette.hairline;
    final double rim = (peakG ?? reach) * perG;
    canvas
      ..drawCircle(centre, rim / 2, ring)
      ..drawCircle(centre, rim, ring);

    // Stroked in the background's colour so neighbouring wedges stay apart.
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = gap
      ..color = background;
    for (final GripDirection direction in GripDirection.values) {
      final double length = reached[direction.index] * perG;
      if (length <= 0) continue;
      final Path wedge = _wedge(centre, length, direction);
      canvas
        ..drawPath(
          wedge,
          Paint()
            ..color = palette.accent.withValues(
              alpha: direction == selected ? 1 : restingAlpha,
            ),
        )
        ..drawPath(wedge, edge);
    }
  }

  static Path _wedge(Offset centre, double length, GripDirection direction) =>
      Path()
        ..moveTo(centre.dx, centre.dy)
        // Canvas angles run clockwise from the right; ours from straight up.
        ..arcTo(
          Rect.fromCircle(center: centre, radius: length),
          direction.angleRad - math.pi / 2 - math.pi / 8,
          math.pi / 4,
          false,
        )
        ..close();

  @override
  bool shouldRepaint(GripWheelPainter old) =>
      !listEquals(old.reached, reached) ||
      old.peakG != peakG ||
      old.selected != selected ||
      old.palette != palette ||
      old.background != background ||
      old.restingAlpha != restingAlpha ||
      old.gap != gap ||
      old.inset != inset;
}
