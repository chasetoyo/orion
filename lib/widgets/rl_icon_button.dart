import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glass.dart';
import 'rl_pressable.dart';

/// A round icon button.
///
/// Bordered, it is a glass disc — the back button and header actions, which
/// float over whatever scrolls beneath them. Plain, it is the bare icon with
/// the same 44pt target.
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

  /// The button's side. Headers that put text beside it size their first line
  /// against this, so the two stay centred on each other.
  static const double extent = 44;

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
      highlightRadius: AppRadii.pill,
      // Apple's 44pt minimum target. Below it, a header control is genuinely
      // harder to hit one-handed in a moving car.
      child: SizedBox.square(
        dimension: extent,
        child: bordered
            ? RlGlass(
                child: Center(
                  child: IconTheme.merge(
                    data: IconThemeData(color: palette.ink, size: 20),
                    child: icon,
                  ),
                ),
              )
            : Center(child: icon),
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
