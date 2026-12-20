import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// Cumulative delta against a reference, on a distance axis.
///
/// **Distance, not time.** Two laps compared by elapsed time stop describing
/// the same corner the moment they diverge; on a distance axis, one x position
/// is one place on the track in both laps, which is the entire reason the view
/// exists. The x values are supplied rather than assumed uniform, because the
/// grid the server returns spans only the stretch both laps actually covered.
///
/// The zero line is drawn and the fill is signed: below zero — faster than the
/// reference — is green, above it red, matching the delta convention the whole
/// app uses. There is no third colour here; purple is the mini-sector best and
/// means something else.
class RlDeltaChart extends StatelessWidget {
  const RlDeltaChart({
    required this.distanceM,
    required this.deltaMs,
    this.progress,
    this.onScrub,
    super.key,
  });

  /// The shared grid. Same length as [deltaMs]; a mismatch is clipped to the
  /// shorter of the two rather than indexed past.
  final List<double> distanceM;

  /// Cumulative milliseconds against the reference. Negative is faster.
  final List<double> deltaMs;

  /// Where the readout marker sits, 0..1 across the grid. Null draws none.
  final double? progress;

  /// Dragging scrubs, so the chart reads a value out as well as drawing one.
  final ValueChanged<double>? onScrub;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        void scrubAt(Offset local) {
          final double usable = constraints.maxWidth - _DeltaPainter.gutter;
          if (usable <= 0) return;
          onScrub?.call(
            ((local.dx - _DeltaPainter.gutter) / usable).clamp(0.0, 1.0),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: onScrub == null
              ? null
              : (DragStartDetails d) => scrubAt(d.localPosition),
          onHorizontalDragUpdate: onScrub == null
              ? null
              : (DragUpdateDetails d) => scrubAt(d.localPosition),
          onTapDown: onScrub == null
              ? null
              : (TapDownDetails d) => scrubAt(d.localPosition),
          child: CustomPaint(
            size: Size.infinite,
            painter: _DeltaPainter(
              distanceM: distanceM,
              deltaMs: deltaMs,
              progress: progress,
              gridColor: palette.hairline,
              zeroColor: palette.inkFaint,
              aheadColor: palette.success,
              behindColor: palette.danger,
              markerColor: palette.accent,
              labelStyle: context.typography.labelSmall!.copyWith(
                color: palette.inkFaint,
              ),
              textDirection: Directionality.of(context),
            ),
          ),
        );
      },
    );
  }
}

class _DeltaPainter extends CustomPainter {
  const _DeltaPainter({
    required this.distanceM,
    required this.deltaMs,
    required this.progress,
    required this.gridColor,
    required this.zeroColor,
    required this.aheadColor,
    required this.behindColor,
    required this.markerColor,
    required this.labelStyle,
    required this.textDirection,
  });

  final List<double> distanceM;
  final List<double> deltaMs;
  final double? progress;
  final Color gridColor;
  final Color zeroColor;
  final Color aheadColor;
  final Color behindColor;
  final Color markerColor;
  final TextStyle labelStyle;
  final ui.TextDirection textDirection;

  /// Left inset for the delta scale labels.
  static const double gutter = 44;
  static const double _padding = AppSpacing.sm;
  static const double _lineWidth = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    final int count = distanceM.length < deltaMs.length
        ? distanceM.length
        : deltaMs.length;
    if (count < 2 || size.width <= gutter || size.height <= 0) return;

    final double left = gutter;
    final double width = size.width - gutter;
    final double top = _padding;
    final double height = size.height - _padding * 2;
    if (height <= 0) return;

    final double firstX = distanceM.first;
    final double lastX = distanceM[count - 1];
    final double spanX = lastX - firstX;
    if (spanX <= 0) return;

    // Symmetric about zero, so the zero line lands in the middle and a lap
    // that is ahead everywhere doesn't look like one that is level.
    double extent = 0;
    for (int i = 0; i < count; i++) {
      final double magnitude = deltaMs[i].abs();
      if (magnitude > extent) extent = magnitude;
    }
    // A dead-level trace still needs a scale, or every point lands on the
    // zero line at an arbitrary height.
    if (extent <= 0) extent = 1;

    double xAt(int i) => left + (distanceM[i] - firstX) / spanX * width;
    double yAt(double delta) =>
        top + height / 2 - (delta / extent) * (height / 2) * 0.92;

    final double zeroY = yAt(0);
    final Paint zeroStroke = Paint()
      ..color = zeroColor
      ..strokeWidth = 1;

    canvas.drawLine(Offset(left, zeroY), Offset(size.width, zeroY), zeroStroke);

    // Two strokes over one path, clipped above and below zero, so the sign of
    // the delta is legible without reading the axis.
    final Path path = Path()..moveTo(xAt(0), yAt(deltaMs[0]));
    for (int i = 1; i < count; i++) {
      path.lineTo(xAt(i), yAt(deltaMs[i]));
    }

    void strokeClipped(Rect clip, Color color) {
      canvas
        ..save()
        ..clipRect(clip)
        ..drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = _lineWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        )
        ..restore();
    }

    // Behind is positive and plots upward, so the top half is the red one.
    strokeClipped(Rect.fromLTRB(left, top, size.width, zeroY), behindColor);
    strokeClipped(
      Rect.fromLTRB(left, zeroY, size.width, top + height),
      aheadColor,
    );

    // The axis is symmetric, so naming its two ends is the whole scale.
    // One decimal from ten seconds up, so the label never wraps the gutter.
    final String scale = (extent / 1000).toStringAsFixed(
      extent >= 10000 ? 1 : 2,
    );
    _label('+$scale', Offset(0, top), canvas);
    _label('−$scale', Offset(0, top + height - 10), canvas);

    if (progress case final double at) {
      final double x = left + at.clamp(0.0, 1.0) * width;
      canvas.drawLine(
        Offset(x, top),
        Offset(x, top + height),
        Paint()
          ..color = markerColor
          ..strokeWidth = 1.5,
      );
    }
  }

  void _label(String text, Offset at, Canvas canvas) {
    TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: textDirection,
      )
      ..layout(maxWidth: gutter - AppSpacing.xs)
      ..paint(canvas, at);
  }

  @override
  bool shouldRepaint(_DeltaPainter old) =>
      old.distanceM != distanceM ||
      old.deltaMs != deltaMs ||
      old.progress != progress ||
      old.aheadColor != aheadColor ||
      old.behindColor != behindColor;
}
