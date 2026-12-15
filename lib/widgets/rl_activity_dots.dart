import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// Three dots breathing in sequence: "this is still working".
///
/// Sits beside a label rather than replacing it — a bare indicator says
/// something is happening, and the pair says what. Used by the pairing screen,
/// where a scan runs for twelve seconds and nothing else on the screen moves in
/// that time, so a static "Scanning…" is indistinguishable from one that has
/// hung.
///
/// Painted rather than assembled from `AnimatedOpacity` widgets so the whole
/// row is one layer that repaints without rebuilding, and inherits the palette
/// for free.
///
/// **The animation repeats for as long as this is mounted**, so `pumpAndSettle`
/// will not return while it is on screen. Widget tests covering a screen that
/// shows one must `pump` a fixed duration instead.
class RlActivityDots extends StatefulWidget {
  const RlActivityDots({this.color, this.dotSize = 5, super.key});

  /// Defaults to the accent, which is what marks the row as active rather than
  /// as another line of muted text.
  final Color? color;

  final double dotSize;

  /// Fixed at three. Two reads as a stutter and four as a progress bar.
  static const int _count = 3;

  /// One full pass of the wave. Slow enough to read as breathing rather than
  /// blinking — a fast pulse reads as an alarm, and waiting on a scan is not
  /// one.
  static const Duration _period = Duration(milliseconds: 1100);

  @override
  State<RlActivityDots> createState() => _RlActivityDotsState();
}

class _RlActivityDotsState extends State<RlActivityDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: RlActivityDots._period,
  );

  @override
  void initState() {
    super.initState();
    _wave.repeat();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.color ?? context.palette.accent;
    final double width =
        widget.dotSize * RlActivityDots._count +
        AppSpacing.xs * (RlActivityDots._count - 1);

    // Reduce Motion is a request to stop moving things, not to hide them: the
    // dots stay, evenly lit, so the row still reads as a status rather than as
    // a gap where one used to be.
    if (MediaQuery.disableAnimationsOf(context)) {
      return CustomPaint(
        size: Size(width, widget.dotSize),
        painter: _DotsPainter(color: color, phase: null),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _wave,
        builder: (BuildContext context, Widget? child) => CustomPaint(
          size: Size(width, widget.dotSize),
          painter: _DotsPainter(color: color, phase: _wave.value),
        ),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter({required this.color, required this.phase});

  final Color color;

  /// Position in the wave, 0–1, or null to paint every dot at rest.
  final double? phase;

  /// Never to nothing. A dot that disappears entirely on every cycle reads as
  /// a rendering fault rather than as activity.
  static const double _dimmest = 0.28;
  static const double _brightest = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final double diameter = size.height;
    final double radius = diameter / 2;
    final Paint paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < RlActivityDots._count; i++) {
      final double alpha;
      if (phase == null) {
        alpha = (_dimmest + _brightest) / 2;
      } else {
        // Each dot trails the one before it by a third of a cycle, so the
        // brightness travels along the row instead of the three flashing
        // together.
        final double offset = (phase! - i / RlActivityDots._count) % 1.0;
        final double wave = (math.sin(offset * 2 * math.pi) + 1) / 2;
        alpha = _dimmest + (_brightest - _dimmest) * wave;
      }

      paint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(i * (diameter + AppSpacing.xs) + radius, radius),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.color != color;
}
