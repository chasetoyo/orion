import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// A stand-in for per-device iconography that hasn't been drawn yet.
///
/// Custom-painted rather than an asset — the house rule for marks and motifs
/// — so it inherits the palette and scales cleanly. Every device gets the
/// same glyph today; nothing here reads the device type.
///
/// It serves two jobs at two very different sizes: the thumbnail on a list
/// card, and the hero image at the top of the detail screen standing in for a
/// product photo. The stroke scales with the box for that reason — a weight
/// that reads as a drawn line at 40pt is a hairline at 150.
class DeviceIconPlaceholder extends StatelessWidget {
  const DeviceIconPlaceholder({this.size = 40, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return CustomPaint(
      size: Size.square(size),
      painter: _DeviceIconPainter(
        fill: palette.accent.withValues(alpha: 0.12),
        mark: palette.accent,
      ),
    );
  }
}

class _DeviceIconPainter extends CustomPainter {
  const _DeviceIconPainter({required this.fill, required this.mark});

  final Color fill;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;

    canvas.drawCircle(center, radius, Paint()..color = fill);

    // A simple hardware glyph: a rounded body with two short leads, legible
    // at list-row scale without claiming to depict any real device.
    final double bodyWidth = size.width * 0.42;
    final double bodyHeight = size.height * 0.3;
    final Rect body = Rect.fromCenter(
      center: center,
      width: bodyWidth,
      height: bodyHeight,
    );
    final double strokeWidth = (size.shortestSide * 0.04).clamp(1.6, 5.0);
    final Paint markPaint = Paint()
      ..color = mark
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        body,
        Radius.circular(size.shortestSide * 0.0625),
      ),
      markPaint,
    );

    final double leadY = center.dy;
    final double leadLength = size.width * 0.12;
    canvas
      ..drawLine(
        Offset(body.left - leadLength, leadY),
        Offset(body.left, leadY),
        markPaint,
      )
      ..drawLine(
        Offset(body.right, leadY),
        Offset(body.right + leadLength, leadY),
        markPaint,
      );
  }

  @override
  bool shouldRepaint(_DeviceIconPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.mark != mark;
}
