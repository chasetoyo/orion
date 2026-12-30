import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// An open dial of ticks, lit up to [value], with [child] in the middle.
///
/// Nothing here knows about scores: callers say what the ends are called and
/// what goes in the centre.
class RlTickGauge extends StatelessWidget {
  const RlTickGauge({
    required this.value,
    required this.child,
    this.startLabel = '',
    this.endLabel = '',
    this.color,
    super.key,
  });

  /// 0 to 1.
  final double value;
  final Widget child;

  /// Under the dial's two ends.
  final String startLabel;
  final String endLabel;

  /// Defaults to the accent.
  final Color? color;

  static const Size _size = Size(270, 222);

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SizedBox.fromSize(
      size: _size,
      child: CustomPaint(
        painter: _GaugePainter(
          value: value.clamp(0.0, 1.0),
          color: color ?? palette.accent,
          track: palette.hairline,
          startLabel: startLabel,
          endLabel: endLabel,
          labelStyle: context.typography.bodySmall!,
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        ),
        // Centred on the dial, which is lower than the box it is in.
        child: Padding(
          padding: EdgeInsets.only(
            top: 2 * _GaugePainter.centreY - _size.height,
          ),
          child: Center(
            child: SizedBox(
              // The dial doesn't grow with text, so what is inside it can't
              // either without meeting the ticks.
              width: _GaugePainter.radius * 1.4,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.value,
    required this.color,
    required this.track,
    required this.startLabel,
    required this.endLabel,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final double value;
  final Color color;
  final Color track;
  final String startLabel;
  final String endLabel;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  static const double radius = 122;
  static const double centreY = 136;
  static const int _steps = 60;

  /// The sweep either side of straight up.
  static const double _reach = math.pi * 2 / 3;
  static const double _lit = 20;
  static const double _unlit = 14;
  static const double _labelX = 88;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, centreY);
    final Paint paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i <= _steps; i++) {
      final double angle = -_reach + 2 * _reach * i / _steps;
      final Offset out = Offset(math.sin(angle), -math.cos(angle));
      final bool on = i / _steps <= value;
      canvas.drawLine(
        centre + out * (radius - (on ? _lit : _unlit)),
        centre + out * radius,
        paint..color = on ? color : track,
      );
    }
    _label(canvas, startLabel, centre.dx - _labelX, size.height);
    _label(canvas, endLabel, centre.dx + _labelX, size.height);
  }

  void _label(Canvas canvas, String text, double x, double bottom) {
    if (text.isEmpty) return;
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
    painter
      ..paint(canvas, Offset(x - painter.width / 2, bottom - painter.height))
      ..dispose();
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.startLabel != startLabel ||
      old.endLabel != endLabel ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}

/// The dial laid flat: a row of ticks, lit up to [value].
class RlTickMeter extends StatelessWidget {
  const RlTickMeter({required this.value, this.color, super.key});

  /// 0 to 1.
  final double value;

  /// Defaults to the accent.
  final Color? color;

  static const int _ticks = 24;
  static const double _height = 18;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        for (int i = 0; i < _ticks; i++)
          SizedBox(
            width: 3,
            height: _height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: i / (_ticks - 1) <= value
                    ? color ?? palette.accent
                    : palette.hairline,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
          ),
      ],
    );
  }
}
