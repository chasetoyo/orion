import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// A square, hairline-bordered icon button. Used in the title bar and as the
/// trailing affordance in list rows.
class RlIconButton extends StatelessWidget {
  const RlIconButton({
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.bordered = true,
    super.key,
  });

  const RlIconButton.plain({
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    super.key,
  }) : bordered = false;

  final Widget icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onPressed,
      scale: 0.9,
      semanticLabel: semanticLabel,
      child: Container(
        // Apple's 44pt minimum target. Below it, a title-bar control is
        // genuinely harder to hit one-handed in a moving car.
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bordered ? palette.surfaceRaised : null,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          border: bordered ? Border.all(color: palette.hairline) : null,
        ),
        child: icon,
      ),
    );
  }
}

/// The drawer trigger.
///
/// Three staggered bars rather than Material's evenly-spaced hamburger — it
/// echoes the start/finish bar in the logo and reads as part of the same set.
class RlMenuIcon extends StatelessWidget {
  const RlMenuIcon({this.color, super.key});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(18, 12),
      painter: _MenuIconPainter(color ?? context.palette.ink),
    );
  }
}

class _MenuIconPainter extends CustomPainter {
  const _MenuIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;

    // Bars of 100%, 62% and 82% width — staggered, not stacked.
    const List<double> widths = <double>[1, 0.62, 0.82];
    for (int i = 0; i < widths.length; i++) {
      final double y = i * (size.height / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width * widths[i], y), paint);
    }
  }

  @override
  bool shouldRepaint(_MenuIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
