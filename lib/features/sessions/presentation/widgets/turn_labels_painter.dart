import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Something said about one point of a line, on a plate beside it.
@immutable
class TurnPin {
  const TurnPin({
    required this.at,
    required this.along,
    required this.side,
    required this.text,
    required this.color,
    this.crossesLine = false,
  });

  /// In screen space, like [along]: the way the car was going.
  final Offset at;
  final Offset along;

  /// Which side of the line the plate sits, 1 or -1.
  final double side;
  final String text;
  final Color color;

  /// Marks the point with a tick across the line. A place rather than a
  /// reading.
  final bool crossesLine;
}

/// A turn's number, for when the whole track is in view.
@immutable
class TurnBadge {
  const TurnBadge({
    required this.at,
    required this.number,
    required this.current,
  });

  final Offset at;
  final int number;
  final bool current;
}

/// The labels over a followed lap, or the turn numbers over a whole one.
///
/// A pin fades in as its point comes on screen, so turns arrive with the car
/// instead of being swapped one for the next.
class TurnLabelsPainter extends CustomPainter {
  const TurnLabelsPainter({
    required this.pins,
    required this.badges,
    required this.style,
    required this.plate,
    required this.lead,
    required this.currentPlate,
    required this.currentInk,
    required this.textScaler,
  });

  final List<TurnPin> pins;
  final List<TurnBadge> badges;

  final TextStyle style;
  final Color plate;

  /// The line from a point to its plate, and the numbers on badges.
  final Color lead;
  final Color currentPlate;
  final Color currentInk;
  final TextScaler textScaler;

  static const double badgeRadius = 14;
  static const double _fade = 48;
  static const double _plateHeight = 28;
  static const double _platePadding = 7;
  static const double _tick = 7;

  @override
  void paint(Canvas canvas, Size size) {
    for (final TurnPin pin in pins) {
      _paintPin(canvas, size, pin);
    }
    for (final TurnBadge badge in badges) {
      canvas.drawCircle(
        badge.at,
        badgeRadius,
        Paint()..color = badge.current ? currentPlate : plate,
      );
      final TextPainter text = _text(
        '${badge.number}',
        badge.current ? currentInk : lead,
      );
      text.paint(canvas, badge.at - text.size.center(Offset.zero));
      text.dispose();
    }
  }

  void _paintPin(Canvas canvas, Size size, TurnPin pin) {
    final double inside = <double>[
      pin.at.dx,
      size.width - pin.at.dx,
      pin.at.dy,
      size.height - pin.at.dy,
    ].reduce(math.min);
    final double opacity = (inside / _fade).clamp(0, 1);
    if (opacity == 0) return;

    final Offset across = Offset(-pin.along.dy, pin.along.dx) * pin.side;
    final TextPainter text = _text(
      pin.text,
      pin.color.withValues(alpha: opacity),
    );
    final double width = text.width + _platePadding * 2;
    final double height = math.max(_plateHeight, text.height + 4);
    final Offset centre =
        pin.at +
        Offset(across.dx * (28 + width / 2), across.dy * (24 + height / 2));
    final Paint line = Paint()
      ..color = lead.withValues(alpha: opacity)
      ..strokeWidth = 1.5;
    // Stops at the plate, which is see-through.
    final Offset back = pin.at - centre;
    final double edge = math.min(
      width / 2 / math.max(back.dx.abs(), 0.001),
      height / 2 / math.max(back.dy.abs(), 0.001),
    );
    if (edge < 1) canvas.drawLine(pin.at, centre + back * edge, line);
    if (pin.crossesLine) {
      canvas.drawLine(
        pin.at - across * _tick,
        pin.at + across * _tick,
        Paint()
          ..color = pin.color.withValues(alpha: opacity)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centre, width: width, height: height),
        const Radius.circular(6),
      ),
      Paint()..color = plate.withValues(alpha: plate.a * opacity),
    );
    text.paint(canvas, centre - text.size.center(Offset.zero));
    text.dispose();
  }

  TextPainter _text(String value, Color color) => TextPainter(
    text: TextSpan(
      text: value,
      style: style.copyWith(color: color),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  // Its points move with the map, so it is only ever rebuilt to be redrawn.
  @override
  bool shouldRepaint(TurnLabelsPainter old) => true;
}
