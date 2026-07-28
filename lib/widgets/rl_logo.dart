import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// The Orion mark: a driving line taken through a corner, crossed by the three
/// stars of Orion's Belt standing in for the start/finish bar.
///
/// The belt sits on the diagonal the real constellation does, and the middle
/// star is the largest — Alnilam is the brightest of the three. That is the
/// whole conceit of the name, so it is worth drawing properly.
///
/// Drawn rather than shipped as an asset so it inherits the palette, scales
/// without artefacts, and stays legible at splash size and tab-bar size alike.
class RlLogoMark extends StatelessWidget {
  const RlLogoMark({required this.size, this.color, this.starColor, super.key});

  final double size;

  /// Defaults to the brand accent.
  final Color? color;

  /// Defaults to the faintest ink, so the belt reads as secondary to the line.
  final Color? starColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        line: color ?? palette.accent,
        star: starColor ?? palette.inkFaint,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.line, required this.star});

  final Color line;
  final Color star;

  /// Belt geometry on the painter's 100-unit design grid: centre x, centre y,
  /// and half-extent per star. Hand-tuned rather than computed so the tilt and
  /// the size graduation survive edits.
  static const List<(double, double, double)> _belt =
      <(double, double, double)>[(6, 88, 4), (19, 80, 5.5), (32, 72, 4)];

  @override
  void paint(Canvas canvas, Size size) {
    final double u = size.width / 100;

    // The driving line: wide entry, tucked apex, open exit.
    final Path racingLine = Path()
      ..moveTo(12 * u, 92 * u)
      ..cubicTo(12 * u, 44 * u, 30 * u, 20 * u, 58 * u, 20 * u)
      ..cubicTo(80 * u, 20 * u, 88 * u, 34 * u, 88 * u, 52 * u);

    canvas.drawPath(
      racingLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11 * u
        ..strokeCap = StrokeCap.square
        ..color = line,
    );

    final Paint starPaint = Paint()..color = star;
    for (final (double x, double y, double half) in _belt) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x * u, y * u),
          width: half * 2 * u,
          height: half * 2 * u,
        ),
        starPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.line != line || oldDelegate.star != star;
}

/// The mark set beside the product name, locked up at a fixed ratio.
class RlWordmark extends StatelessWidget {
  const RlWordmark({required this.label, this.markSize = 34, super.key});

  final String label;
  final double markSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlLogoMark(size: markSize),
        SizedBox(width: markSize * 0.34),
        Text(
          label.toUpperCase(),
          style: context.typography.headlineMedium?.copyWith(
            fontSize: markSize * 0.7,
            letterSpacing: markSize * 0.045,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
