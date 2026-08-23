import 'dart:ui' show PathMetric;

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
  const RlLogoMark({
    required this.size,
    this.color,
    this.starColor,
    this.progress = 1,
    super.key,
  });

  final double size;

  /// Defaults to the brand accent.
  final Color? color;

  /// Defaults to the faintest ink, so the belt reads as secondary to the line.
  final Color? starColor;

  /// How much of the mark has been drawn, 0–1.
  ///
  /// The line is taken through the corner first and the belt lights up behind
  /// it, star by star — the mark assembles the way a lap does rather than
  /// fading in as a block. Everywhere but the splash this stays at 1, which
  /// paints exactly what it always did.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        line: color ?? palette.accent,
        star: starColor ?? palette.inkFaint,
        progress: progress,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({
    required this.line,
    required this.star,
    required this.progress,
  });

  final Color line;
  final Color star;
  final double progress;

  /// The line has the first two thirds of the run to itself; the belt lights
  /// up over the last third, one star at a time.
  static const double _beltStart = 0.62;

  /// Belt geometry on the painter's 100-unit design grid: centre x, centre y,
  /// and half-extent per star. Hand-tuned rather than computed so the tilt and
  /// the size graduation survive edits.
  static const List<(double, double, double)> _belt =
      <(double, double, double)>[(6, 88, 4), (19, 80, 5.5), (32, 72, 4)];

  @override
  void paint(Canvas canvas, Size size) {
    final double u = size.width / 100;
    if (progress <= 0) return;

    // The driving line: wide entry, tucked apex, open exit.
    final Path racingLine = Path()
      ..moveTo(12 * u, 92 * u)
      ..cubicTo(12 * u, 44 * u, 30 * u, 20 * u, 58 * u, 20 * u)
      ..cubicTo(80 * u, 20 * u, 88 * u, 34 * u, 88 * u, 52 * u);

    final double lineProgress = (progress / _beltStart).clamp(0.0, 1.0);

    canvas.drawPath(
      lineProgress >= 1 ? racingLine : _trim(racingLine, lineProgress),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11 * u
        ..strokeCap = StrokeCap.square
        ..color = line,
    );

    final Paint starPaint = Paint()..color = star;
    for (int i = 0; i < _belt.length; i++) {
      // Each star owns an equal slice of the belt's window, so they arrive in
      // order rather than all three at the end of the line.
      final double slice = (1 - _beltStart) / _belt.length;
      final double t = ((progress - _beltStart - i * slice) / slice).clamp(
        0.0,
        1.0,
      );
      if (t <= 0) continue;

      final (double x, double y, double half) = _belt[i];
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x * u, y * u),
          width: half * 2 * u * t,
          height: half * 2 * u * t,
        ),
        starPaint,
      );
    }
  }

  /// The first [fraction] of [path], measured along its length.
  static Path _trim(Path path, double fraction) {
    final Path drawn = Path();
    for (final PathMetric metric in path.computeMetrics()) {
      drawn.addPath(
        metric.extractPath(0, metric.length * fraction),
        Offset.zero,
      );
    }
    return drawn;
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.line != line ||
      oldDelegate.star != star ||
      oldDelegate.progress != progress;
}

/// The mark set beside the product name, locked up at a fixed ratio.
class RlWordmark extends StatelessWidget {
  const RlWordmark({
    required this.label,
    this.markSize = 34,
    this.markProgress = 1,
    this.labelReveal = 1,
    super.key,
  });

  final String label;
  final double markSize;

  /// Forwarded to [RlLogoMark.progress].
  final double markProgress;

  /// How far the name has come out from behind the mark, 0–1.
  ///
  /// Moved with a [Transform], not a layout change, so the lockup keeps its
  /// full width throughout and a centred wordmark doesn't drift while it
  /// arrives.
  final double labelReveal;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlLogoMark(size: markSize, progress: markProgress),
        SizedBox(width: markSize * 0.34),
        Opacity(
          opacity: labelReveal.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-(1 - labelReveal) * markSize * 0.35, 0),
            child: Text(
              label.toUpperCase(),
              style: context.typography.headlineMedium?.copyWith(
                fontSize: markSize * 0.7,
                letterSpacing: markSize * 0.045,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
