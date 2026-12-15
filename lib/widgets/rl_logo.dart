import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// The Orion mark: a circuit drawn as one near-closed lap, opened at the top
/// left, with the three stars of Orion's Belt set in the gap.
///
/// The belt sits on the diagonal the real constellation does, and the middle
/// star is the largest — Alnilam is the brightest of the three. That is the
/// whole conceit of the name, so it is worth drawing properly. Belt and lap are
/// the same tone: they are one mark, not a mark with an ornament on it.
///
/// Drawn rather than shipped as an asset so it inherits the palette, scales
/// without artefacts, and stays legible at splash size and tab-bar size alike.
/// Geometry transcribed from `assets/logo-mark.svg` in the design system, on
/// its own 100-unit grid.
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

  /// Defaults to [color]. Split out only so a caller that needs the belt to
  /// recede can say so; the design system draws both in the accent.
  final Color? starColor;

  /// How much of the mark has been drawn, 0–1.
  ///
  /// The lap is taken first and the belt lights up in the gap behind it, star
  /// by star — the mark assembles the way a lap does rather than fading in as
  /// a block. Everywhere but the splash this stays at 1, which paints the mark
  /// whole.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final Color line = color ?? context.palette.accent;
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        line: line,
        star: starColor ?? line,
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

  /// The lap has the first two thirds of the run to itself; the belt lights
  /// up over the last third, one star at a time.
  static const double _beltStart = 0.62;

  /// The lap, on the 100-unit design grid: a circle of radius 33 about the
  /// centre, opened at the top left. Angles run clockwise from three o'clock,
  /// which is how Flutter measures them on a screen.
  static const double _radius = 33;
  static const double _stroke = 13;
  static const double _startAngle = 263 * math.pi / 180;
  static const double _sweepAngle = 284 * math.pi / 180;

  /// Belt geometry on the same grid: centre x, centre y, radius. Set in the
  /// lap's opening, on the diagonal the constellation sits at, with Alnilam
  /// largest in the middle.
  static const List<(double, double, double)> _belt =
      <(double, double, double)>[
        (19.94, 33.38, 4),
        (26.66, 26.66, 5.6),
        (33.38, 19.94, 4),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final double u = size.width / 100;
    if (progress <= 0) return;

    final Path lap = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(50 * u, 50 * u), radius: _radius * u),
        _startAngle,
        _sweepAngle,
      );

    final double lapProgress = (progress / _beltStart).clamp(0.0, 1.0);

    canvas.drawPath(
      lapProgress >= 1 ? lap : _trim(lap, lapProgress),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke * u
        ..strokeCap = StrokeCap.round
        ..color = line,
    );

    final Paint starPaint = Paint()..color = star;
    for (int i = 0; i < _belt.length; i++) {
      // Each star owns an equal slice of the belt's window, so they arrive in
      // order rather than all three at the end of the lap.
      final double slice = (1 - _beltStart) / _belt.length;
      final double t = ((progress - _beltStart - i * slice) / slice).clamp(
        0.0,
        1.0,
      );
      if (t <= 0) continue;

      final (double x, double y, double radius) = _belt[i];
      canvas.drawCircle(Offset(x * u, y * u), radius * u * t, starPaint);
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
        // Tighter than it looks on paper: the lap is a circle, so its bounding
        // box carries air on the right that a squared-off mark did not.
        SizedBox(width: markSize * 0.22),
        Opacity(
          opacity: labelReveal.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-(1 - labelReveal) * markSize * 0.35, 0),
            child: Text(
              // Lowercase and tracked in, per the design system. The name is
              // set as a wordmark rather than as a heading — uppercase and
              // wide tracking read as a label for something, which is the one
              // thing a brand mark must not do.
              label.toLowerCase(),
              style: context.typography.headlineMedium?.copyWith(
                fontSize: markSize * 0.78,
                letterSpacing: -markSize * 0.02,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
