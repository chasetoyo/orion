import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/grip_directions.dart';

/// How much grip the car used in each of eight directions, as wedges against
/// the session's peak.
///
/// The wedges come from the envelope the Control score is computed from, so a
/// short one is the reason the score is low.
class GgPlot extends StatelessWidget {
  const GgPlot({required this.gg, this.peakG, super.key});

  final ApiSessionGg gg;

  /// Overrides the response's own peak, for a screen already showing the
  /// summary's figure.
  final double? peakG;

  static const double _maxSize = 320;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? peak = peakG ?? gg.measuredPeakG;
    final String? peakText = peak?.toStringAsFixed(2);
    final GripDirection? weakest = weakestGrip(gg);

    return Column(
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxSize),
          child: AspectRatio(
            aspectRatio: 1,
            child: Semantics(
              image: true,
              label: peakText == null
                  ? strings.scoreGgDiagramLabelNoPeak
                  : strings.scoreGgDiagramLabel(peakText),
              child: CustomPaint(
                size: Size.infinite,
                painter: _GripPainter(
                  gg: gg,
                  peakG: peak,
                  weakest: weakest,
                  palette: palette,
                  labelStyle: context.typography.labelSmall!.copyWith(
                    fontSize: 10,
                    color: palette.inkMuted,
                  ),
                  strings: strings,
                  textDirection: Directionality.of(context),
                ),
              ),
            ),
          ),
        ),
        if (peakText != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.accent, width: 2),
                ),
                child: const SizedBox.square(dimension: 10),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                strings.scoreLegendPeak(peakText),
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
        ],
        if (weakest != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            strings.ggWeakest(weakest.name),
            textAlign: TextAlign.center,
            style: context.typography.bodyMedium?.copyWith(color: palette.ink),
          ),
        ],
      ],
    );
  }
}

class _GripPainter extends CustomPainter {
  const _GripPainter({
    required this.gg,
    required this.peakG,
    required this.weakest,
    required this.palette,
    required this.labelStyle,
    required this.strings,
    required this.textDirection,
  });

  final ApiSessionGg gg;
  final double? peakG;
  final GripDirection? weakest;
  final AppPalette palette;
  final TextStyle labelStyle;
  final AppStrings strings;
  final TextDirection textDirection;

  /// Room outside the outer ring for the axis labels.
  static const double _inset = AppSpacing.xl;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.shortestSide / 2 - _inset;
    if (radius <= 0) return;
    final Offset centre = size.center(Offset.zero);
    final List<double> reached = gripByDirection(gg.sectors);

    // Rings at round numbers, growing only as far as the car went.
    final double reach = math.max(peakG ?? 0, reached.reduce(math.max));
    final double step = reach > 2 ? 1 : 0.5;
    final int rings = math.max(2, (reach / step).ceil());
    final double perG = radius / (rings * step);

    final Paint grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = palette.hairline;
    for (int i = 1; i <= rings; i++) {
      canvas.drawCircle(centre, radius * i / rings, grid);
    }

    // Stroked in the surface colour so neighbouring wedges stay apart.
    final Paint gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = palette.canvas;
    for (final GripDirection direction in GripDirection.values) {
      final double length = reached[direction.index] * perG;
      if (length <= 0) continue;
      // Canvas angles run clockwise from the right; ours from straight up.
      final Path wedge = Path()
        ..moveTo(centre.dx, centre.dy)
        ..arcTo(
          Rect.fromCircle(center: centre, radius: length),
          direction.angleRad - math.pi / 2 - math.pi / 8,
          math.pi / 4,
          false,
        )
        ..close();
      canvas
        ..drawPath(
          wedge,
          Paint()
            ..color = palette.accent.withValues(
              alpha: direction == weakest ? 1 : 0.35,
            ),
        )
        ..drawPath(wedge, gap);
    }

    if (peakG case final double peak) {
      canvas.drawCircle(
        centre,
        peak * perG,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = palette.accent,
      );
    }

    // Up the power side, which is never the highlighted wedge.
    for (int i = 1; i <= rings; i++) {
      _text(
        canvas,
        strings.scoreGgRing((step * i).toStringAsFixed(1)),
        Offset(centre.dx, centre.dy - radius * i / rings + 8),
      );
    }
    final TextStyle spaced = labelStyle.copyWith(letterSpacing: 1.2);
    final double edge = radius + _inset / 2;
    _text(
      canvas,
      strings.scoreGgAccel,
      centre.translate(0, -edge),
      style: spaced,
    );
    _text(
      canvas,
      strings.scoreGgBrake,
      centre.translate(0, edge),
      style: spaced,
    );
    _text(
      canvas,
      strings.scoreGgLeft,
      centre.translate(-edge, 0),
      style: spaced,
    );
    _text(
      canvas,
      strings.scoreGgRight,
      centre.translate(edge, 0),
      style: spaced,
    );
  }

  void _text(Canvas canvas, String text, Offset at, {TextStyle? style}) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style ?? labelStyle),
      textDirection: textDirection,
    )..layout();
    painter
      ..paint(canvas, at - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(_GripPainter old) =>
      old.gg != gg ||
      old.peakG != peakG ||
      old.palette != palette ||
      old.labelStyle != labelStyle;
}
