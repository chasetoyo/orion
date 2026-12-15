import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_map.dart';

/// The ground track, each segment coloured by what the channel read there.
///
/// One segment per pair of consecutive points rather than one path in one
/// colour, which is the whole point: a lap drawn in a single hue says where the
/// car went, and this says what it was doing there.
///
/// `min` and `max` come with the payload, so the scale is fixed before the
/// first segment is drawn — no second pass, and no colours that shift as the
/// map is panned.
class TraceMapOverlay extends StatelessWidget {
  const TraceMapOverlay({required this.camera, required this.trace, super.key});

  final MapCamera camera;
  final ApiSessionTrace trace;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RepaintBoundary(
      child: CustomPaint(
        painter: _TracePainter(
          camera: camera,
          trace: trace,
          cool: palette.channelRampCool,
          hot: palette.channelRampHot,
          halo: palette.canvas,
        ),
      ),
    );
  }
}

class _TracePainter extends CustomPainter {
  const _TracePainter({
    required this.camera,
    required this.trace,
    required this.cool,
    required this.hot,
    required this.halo,
  });

  final MapCamera camera;
  final ApiSessionTrace trace;
  final Color cool;
  final Color hot;
  final Color halo;

  static const double _width = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final List<ApiTracePoint> points = trace.points;
    if (points.length < 2) return;

    // A flat channel — a session held at one speed — would divide by zero;
    // it renders in a single colour instead, which is the honest picture.
    final double span = trace.max - trace.min;

    final Path outline = Path()
      ..moveTo(
        camera.toScreen(points.first.position).dx,
        camera.toScreen(points.first.position).dy,
      );
    for (int i = 1; i < points.length; i++) {
      final Offset at = camera.toScreen(points[i].position);
      outline.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(
      outline,
      Paint()
        ..color = halo.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width + 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (int i = 1; i < points.length; i++) {
      // A gap between laps would otherwise be drawn as a straight line across
      // the infield; consecutive points on the same lap are the only pairs
      // that describe a stretch of track.
      if (points[i].lapNumber != points[i - 1].lapNumber) continue;

      final double t = span <= 0
          ? 0.5
          : ((points[i].value - trace.min) / span).clamp(0.0, 1.0);
      canvas.drawLine(
        camera.toScreen(points[i - 1].position),
        camera.toScreen(points[i].position),
        Paint()
          ..color = Color.lerp(cool, hot, t)!
          ..strokeWidth = _width
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.camera != camera || old.trace != trace || old.cool != cool;
}
