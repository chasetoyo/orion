import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// Floating chrome: the tab bar, round header buttons, the search pill.
///
/// The one place the app blurs what is behind it. Chrome that floats over a
/// scrolling list has to stay legible over whatever passes under it, and a
/// solid fill would read as a hole cut in the content rather than as a
/// control resting on it. Cards, rows and sheets of content stay solid.
class RlGlass extends StatelessWidget {
  const RlGlass({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadii.pill)),
    this.sheet = false,
    this.shadow = true,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// Denser fill and an upward shadow, for a bottom sheet.
  final bool sheet;

  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? <BoxShadow>[
                BoxShadow(
                  color: palette.glassShadow,
                  blurRadius: sheet ? 40 : 28,
                  offset: Offset(0, sheet ? -12 : 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: sheet ? 30 : 22,
            sigmaY: sheet ? 30 : 22,
          ),
          child: CustomPaint(
            foregroundPainter: _RimPainter(
              borderRadius: borderRadius,
              rim: palette.glassRim,
              highlight: palette.glassHighlight,
            ),
            child: ColoredBox(
              color: sheet ? palette.sheetFill : palette.glassFill,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The 1px inner edge, brighter along the top where light would catch it.
class _RimPainter extends CustomPainter {
  const _RimPainter({
    required this.borderRadius,
    required this.rim,
    required this.highlight,
  });

  final BorderRadius borderRadius;
  final Color rim;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect outer = borderRadius.toRRect(Offset.zero & size).deflate(0.5);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = rim,
    );
    // Only the top few points carry the highlight; it fades out before the
    // corners turn downward so the sides keep the plain rim.
    final double fade = (12 / size.height).clamp(0.0, 1.0);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[highlight, highlight.withValues(alpha: 0)],
          stops: <double>[0, fade],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RimPainter oldDelegate) =>
      oldDelegate.rim != rim ||
      oldDelegate.highlight != highlight ||
      oldDelegate.borderRadius != borderRadius;
}
