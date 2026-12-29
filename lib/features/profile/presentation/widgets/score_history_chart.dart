import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_theme.dart';

/// Every scored session as a dot, oldest on the left, with the average drawn
/// through them.
///
/// Dots rather than a line: sessions are separate days at different tracks,
/// and a line between two of them would draw scores that never happened. They
/// are spaced evenly, so a winter off doesn't squeeze a season into a corner.
class ScoreHistoryChart extends StatelessWidget {
  const ScoreHistoryChart({
    required this.scores,
    required this.average,
    required this.semanticLabel,
    super.key,
  });

  /// 0–10, oldest first.
  final List<double> scores;
  final double average;
  final String semanticLabel;

  static const double height = 196;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      label: semanticLabel,
      image: true,
      child: CustomPaint(
        size: const Size(double.infinity, height),
        painter: _ScoreHistoryPainter(
          scores: <int>[
            for (final double score in scores) ScoreScale.shown(score),
          ],
          average: average * 10,
          dot: palette.accent,
          ink: palette.ink,
          grid: palette.hairline,
          labelStyle: context.typography.bodySmall!.copyWith(fontSize: 12),
        ),
      ),
    );
  }
}

class _ScoreHistoryPainter extends CustomPainter {
  const _ScoreHistoryPainter({
    required this.scores,
    required this.average,
    required this.dot,
    required this.ink,
    required this.grid,
    required this.labelStyle,
  });

  static const int _top = 100;
  static const int _step = 20;

  /// Where the scale starts unless a score falls under it. Few sessions score
  /// below this, and starting at zero would flatten the ones that don't.
  static const int _usualFloor = 40;

  static const double _axisWidth = 30;
  static const double _bestRadius = 7;
  static const double _inset = _bestRadius + 2;

  final List<int> scores;
  final double average;
  final Color dot;
  final Color ink;
  final Color grid;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.isEmpty) return;
    final int lowest = scores.reduce(math.min);
    final int floor = math.min(_usualFloor, lowest ~/ _step * _step);
    double y(num value) =>
        _inset +
        (size.height - _inset * 2) * (1 - (value - floor) / (_top - floor));

    final Paint gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (int value = floor; value <= _top; value += _step) {
      canvas.drawLine(
        Offset(_axisWidth, y(value)),
        Offset(size.width, y(value)),
        gridPaint,
      );
      final TextPainter label = TextPainter(
        text: TextSpan(text: '$value', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(0, y(value) - label.height / 2));
      label.dispose();
    }

    final double left = _axisWidth + _inset;
    final double width = size.width - _inset - left;
    final double gap = scores.length < 2 ? width : width / (scores.length - 1);
    double x(int i) => scores.length < 2 ? left + width / 2 : left + gap * i;

    // Smaller dots once they would run into each other.
    final double radius = (gap * 0.6).clamp(2.0, 4.0);
    // The newest of a tie, which is the one the profile names.
    final int best = scores.lastIndexOf(scores.reduce(math.max));
    final Paint dotPaint = Paint()..color = dot.withValues(alpha: 0.6);
    for (int i = 0; i < scores.length; i++) {
      if (i == best) continue;
      canvas.drawCircle(Offset(x(i), y(scores[i])), radius, dotPaint);
    }

    final Paint averagePaint = Paint()
      ..color = ink
      ..strokeWidth = 1.5;
    for (double at = _axisWidth; at < size.width; at += 8) {
      canvas.drawLine(
        Offset(at, y(average)),
        Offset(math.min(at + 4, size.width), y(average)),
        averagePaint,
      );
    }

    final Offset peak = Offset(x(best), y(scores[best]));
    canvas
      ..drawCircle(peak, _bestRadius, Paint()..color = dot)
      ..drawCircle(
        peak,
        _bestRadius,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_ScoreHistoryPainter oldDelegate) => true;
}
