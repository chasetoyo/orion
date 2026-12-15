import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../widgets/rl_map.dart';

/// Two driving lines on one map: the lap being examined, and the reference.
///
/// **Both, always.** One line alone says nothing — the whole claim of the
/// comparison view is *where* the laps differ, and that is only visible as a
/// divergence between two traces. The reference is drawn first and thinner so
/// the examined lap reads as the subject rather than as one of a pair.
///
/// A marker follows the scrubbed position along the examined lap, so the point
/// under the finger on the delta trace is the point on the track a driver is
/// looking at. The two views are one instrument.
class DeltaMapOverlay extends StatelessWidget {
  const DeltaMapOverlay({
    required this.camera,
    required this.path,
    required this.referencePath,
    this.markerIndex,
    super.key,
  });

  final MapCamera camera;
  final List<GeoPoint> path;
  final List<GeoPoint> referencePath;

  /// Index into [path] of the scrubbed point, or null when nothing is
  /// scrubbed.
  final int? markerIndex;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RepaintBoundary(
      child: CustomPaint(
        painter: _DeltaMapPainter(
          camera: camera,
          path: path,
          referencePath: referencePath,
          markerIndex: markerIndex,
          lapColor: palette.accent,
          referenceColor: palette.inkFaint,
          halo: palette.canvas,
          markerColor: palette.ink,
        ),
      ),
    );
  }
}

class _DeltaMapPainter extends CustomPainter {
  const _DeltaMapPainter({
    required this.camera,
    required this.path,
    required this.referencePath,
    required this.markerIndex,
    required this.lapColor,
    required this.referenceColor,
    required this.halo,
    required this.markerColor,
  });

  final MapCamera camera;
  final List<GeoPoint> path;
  final List<GeoPoint> referencePath;
  final int? markerIndex;
  final Color lapColor;
  final Color referenceColor;
  final Color halo;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    _stroke(canvas, referencePath, referenceColor, 2.4);
    _stroke(canvas, path, lapColor, 3.2);

    if (markerIndex case final int index) {
      if (index >= 0 && index < path.length) {
        final Offset at = camera.toScreen(path[index]);
        canvas
          ..drawCircle(at, 6, Paint()..color = halo)
          ..drawCircle(at, 4, Paint()..color = markerColor);
      }
    }
  }

  void _stroke(
    Canvas canvas,
    List<GeoPoint> points,
    Color color,
    double width,
  ) {
    if (points.length < 2) return;

    final Path line = Path()
      ..moveTo(
        camera.toScreen(points.first).dx,
        camera.toScreen(points.first).dy,
      );
    for (int i = 1; i < points.length; i++) {
      final Offset at = camera.toScreen(points[i]);
      line.lineTo(at.dx, at.dy);
    }

    // A halo under every line, the same trick the track overlay uses: satellite
    // and street tiles both carry stretches these colours vanish against.
    canvas
      ..drawPath(
        line,
        Paint()
          ..color = halo.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_DeltaMapPainter old) =>
      old.camera != camera ||
      old.path != path ||
      old.referencePath != referencePath ||
      old.markerIndex != markerIndex ||
      old.lapColor != lapColor;
}
