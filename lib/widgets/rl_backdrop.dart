import 'package:material_ui/material_ui.dart';

import '../core/theme/app_gradients.dart';
import '../core/theme/app_theme.dart';

/// Page background: a single low-contrast vertical gradient, with an optional
/// pair of racing-line arcs drawn at very low opacity.
///
/// Kept deliberately quiet — the texture should be noticed only once.
class RlBackdrop extends StatelessWidget {
  const RlBackdrop({required this.child, this.showLines = false, super.key});

  final Widget child;

  /// Draws the arc motif. Reserved for the splash and auth screens; content
  /// screens use the plain gradient.
  final bool showLines;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppGradients.canvas(palette)),
      child: showLines
          ? CustomPaint(
              painter: _TrackLinesPainter(
                palette.accent.withValues(alpha: palette.isDark ? 0.10 : 0.07),
              ),
              child: child,
            )
          : child,
    );
  }
}

class _TrackLinesPainter extends CustomPainter {
  const _TrackLinesPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;

    // Two nested arcs sweeping off the right edge, echoing the logo's corner.
    for (final double scale in <double>[1.0, 0.78]) {
      final Path path = Path()
        ..moveTo(-size.width * 0.1, size.height * (0.30 * scale))
        ..cubicTo(
          size.width * 0.45,
          size.height * (0.16 * scale),
          size.width * 0.72,
          size.height * (0.44 * scale),
          size.width * 1.1,
          size.height * (0.30 * scale),
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_TrackLinesPainter oldDelegate) =>
      oldDelegate.color != color;
}
