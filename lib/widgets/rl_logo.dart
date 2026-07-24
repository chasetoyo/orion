import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// The RaceLine mark: a driving line taken through a corner, crossed by the
/// start/finish bar.
///
/// Drawn rather than shipped as an asset so it inherits the palette, scales
/// without artefacts, and stays legible at splash size and tab-bar size alike.
class RlLogoMark extends StatelessWidget {
  const RlLogoMark({required this.size, this.color, super.key});

  final double size;

  /// Defaults to the brand accent.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        line: color ?? context.palette.accent,
        rail: context.palette.inkFaint,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.line, required this.rail});

  final Color line;
  final Color rail;

  @override
  void paint(Canvas canvas, Size size) {
    final double u = size.width / 100;

    // The driving line: wide entry, tucked apex, open exit.
    final Path racingLine = Path()
      ..moveTo(12 * u, 92 * u)
      ..cubicTo(12 * u, 44 * u, 30 * u, 20 * u, 58 * u, 20 * u)
      ..cubicTo(80 * u, 20 * u, 88 * u, 34 * u, 88 * u, 52 * u);

    canvas
      ..drawPath(
        racingLine,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11 * u
          ..strokeCap = StrokeCap.square
          ..color = line,
      )
      // The start/finish bar, cutting across the entry.
      ..drawLine(
        Offset(0 * u, 78 * u),
        Offset(32 * u, 78 * u),
        Paint()
          ..strokeWidth = 7 * u
          ..strokeCap = StrokeCap.square
          ..color = rail,
      );
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.line != line || oldDelegate.rail != rail;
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
