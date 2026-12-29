import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// The shape of a driver's scores over time, with no axis. The figure beside
/// it and the screen behind it carry the numbers.
class ScoreSparkline extends StatelessWidget {
  const ScoreSparkline({required this.scores, super.key});

  static const Size _size = Size(84, 30);

  /// More points than this turn to noise at this width.
  static const int _maxPoints = 40;

  /// Oldest first.
  final List<double> scores;

  @override
  Widget build(BuildContext context) {
    // One point has no shape to draw.
    if (scores.length < 2) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: CustomPaint(
        size: _size,
        painter: _SparklinePainter(
          scores: scores.length > _maxPoints
              ? scores.sublist(scores.length - _maxPoints)
              : scores,
          color: context.palette.accent,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.scores, required this.color});

  static const double _inset = 2;

  final List<double> scores;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    double low = scores.first;
    double high = scores.first;
    for (final double score in scores) {
      if (score < low) low = score;
      if (score > high) high = score;
    }
    final double range = high - low;
    final double width = size.width - _inset * 2;
    final double height = size.height - _inset * 2;

    final Path path = Path();
    for (int i = 0; i < scores.length; i++) {
      final double x = _inset + width * i / (scores.length - 1);
      final double share = range == 0 ? 0.5 : (scores[i] - low) / range;
      final double y = _inset + height * (1 - share);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.scores != scores || oldDelegate.color != color;
}
