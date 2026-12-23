import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';

/// The g-g diagram as the Control screen draws it: rings at fixed g, the
/// samples as a cloud, and the peak the score is measured by as its own ring.
///
/// Rings at round numbers rather than scaled to the car, so 1.0g means the
/// same here on every session and a driver can see how far they reached
/// without reading an axis. The rings grow past 1.5g only when a sample
/// would otherwise fall off the edge.
class ControlGgDiagram extends StatelessWidget {
  const ControlGgDiagram({
    required this.points,
    required this.peakG,
    super.key,
  });

  final List<ApiGgPoint> points;

  /// The 95th-percentile load, so dots outside its ring are expected. Null
  /// when the session has no figure; the diagram is then drawn without one.
  final double? peakG;

  static const double _width = 250;
  static const double _height = 262;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? peak = peakG?.toStringAsFixed(2);
    final TextStyle legend = context.typography.bodySmall!.copyWith(
      color: palette.inkMuted,
    );

    return Column(
      children: <Widget>[
        Semantics(
          image: true,
          label: peak == null
              ? strings.scoreGgDiagramLabelNoPeak
              : strings.scoreGgDiagramLabel(peak),
          child: CustomPaint(
            size: const Size(_width, _height),
            painter: _GgPainter(
              points: points,
              peakG: peakG,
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
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.lg,
          children: <Widget>[
            _Key(
              color: palette.ink.withValues(alpha: 0.55),
              label: strings.scoreLegendSamples,
              style: legend,
            ),
            if (peak != null)
              _Key(
                color: palette.accent,
                label: strings.scoreLegendPeak(peak),
                style: legend,
              ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label, required this.style});

  final Color color;
  final String label;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 10),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(label, style: style),
      ],
    );
  }
}

class _GgPainter extends CustomPainter {
  const _GgPainter({
    required this.points,
    required this.peakG,
    required this.palette,
    required this.labelStyle,
    required this.strings,
    required this.textDirection,
  });

  final List<ApiGgPoint> points;
  final double? peakG;
  final AppPalette palette;
  final TextStyle labelStyle;
  final AppStrings strings;
  final TextDirection textDirection;

  /// The outer ring's radius, and its centre's offset from the top-left.
  static const double _radius = 114;
  static const Offset _centre = Offset(125, 125);
  static const int _rings = 3;

  @override
  void paint(Canvas canvas, Size size) {
    // The points are a thinned set, so the peak can lie beyond all of them.
    double reach = peakG ?? 0;
    for (final ApiGgPoint p in points) {
      reach = math.max(reach, math.sqrt(p.latG * p.latG + p.longG * p.longG));
    }
    // 0.5g a ring, unless the car went further — then the next half-g up.
    final double outerG = math.max(1.5, (reach * 2).ceil() / 2);
    final double perG = _radius / outerG;

    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = palette.hairline;
    for (int i = 1; i <= _rings; i++) {
      canvas.drawCircle(_centre, _radius * i / _rings, ring);
    }
    final Paint cross = Paint()
      ..strokeWidth = 1
      ..color = palette.hairline;
    canvas
      ..drawLine(
        Offset(_centre.dx - _radius, _centre.dy),
        Offset(_centre.dx + _radius, _centre.dy),
        cross,
      )
      ..drawLine(
        Offset(_centre.dx, _centre.dy - _radius),
        Offset(_centre.dx, _centre.dy + _radius),
        cross,
      );

    // Positive longitudinal (power) up, positive lateral right — the same
    // convention as the full g-g screen.
    Offset place(ApiGgPoint p) =>
        Offset(_centre.dx + p.latG * perG, _centre.dy - p.longG * perG);

    final Paint sample = Paint()..color = palette.ink.withValues(alpha: 0.55);
    for (final ApiGgPoint p in points) {
      canvas.drawCircle(place(p), 2.4, sample);
    }
    if (peakG case final double peak) {
      canvas.drawCircle(
        _centre,
        peak * perG,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = palette.accent,
      );
    }

    for (int i = 1; i <= _rings; i++) {
      final double g = outerG * i / _rings;
      _text(
        canvas,
        strings.scoreGgRing(g.toStringAsFixed(1)),
        // Just inside the ring it names, so the outer label clears BRAKE.
        Offset(_centre.dx + 3, _centre.dy + _radius * i / _rings - 13),
      );
    }
    final TextStyle spaced = labelStyle.copyWith(letterSpacing: 1.2);
    _text(
      canvas,
      strings.scoreGgAccel,
      Offset(_centre.dx, 0),
      style: spaced,
      center: true,
    );
    _text(
      canvas,
      strings.scoreGgBrake,
      Offset(_centre.dx, size.height - 13),
      style: spaced,
      center: true,
    );
    _text(
      canvas,
      strings.scoreGgLeft,
      Offset(4, _centre.dy - 14),
      style: spaced,
    );
    _text(
      canvas,
      strings.scoreGgRight,
      Offset(size.width - 4, _centre.dy - 14),
      style: spaced,
      alignEnd: true,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at, {
    TextStyle? style,
    bool center = false,
    bool alignEnd = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style ?? labelStyle),
      textDirection: textDirection,
    )..layout();
    double dx = at.dx;
    if (center) dx -= painter.width / 2;
    if (alignEnd) dx -= painter.width;
    painter
      ..paint(canvas, Offset(dx, at.dy))
      ..dispose();
  }

  @override
  bool shouldRepaint(_GgPainter old) =>
      old.points != points ||
      old.peakG != peakG ||
      old.palette != palette ||
      old.labelStyle != labelStyle;
}
