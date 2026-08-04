import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import 'track_layout_geometry.dart';

/// The drawn layout, laid over the map at the coordinates it actually
/// occupies.
///
/// The same shape as the row icon, but nothing about it is normalised — every
/// vertex goes through the camera, so the outline sits on the tarmac in the
/// tiles underneath rather than beside it. Zooming in far enough is the check:
/// the line should follow the road.
class TrackMapOverlay extends StatelessWidget {
  const TrackMapOverlay({
    required this.outline,
    required this.camera,
    super.key,
  });

  final TrackOutline outline;
  final MapCamera camera;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RepaintBoundary(
      child: CustomPaint(
        painter: _TrackMapOverlayPainter(
          outline: outline,
          camera: camera,
          stroke: palette.ink,
          halo: palette.canvas,
          accent: palette.accent,
        ),
      ),
    );
  }
}

class _TrackMapOverlayPainter extends CustomPainter {
  const _TrackMapOverlayPainter({
    required this.outline,
    required this.camera,
    required this.stroke,
    required this.halo,
    required this.accent,
  });

  final TrackOutline outline;
  final MapCamera camera;
  final Color stroke;
  final Color halo;
  final Color accent;

  /// Wide enough to read as the racing line at a glance, narrow enough that
  /// at street zoom it doesn't swallow the road it is tracing.
  static const double _width = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final List<GeoHandles>? handles = outline.handles;
    final Path path = buildLayoutPath(
      points: <Offset>[
        for (final GeoPoint vertex in outline.vertices) camera.toScreen(vertex),
      ],
      handles: handles == null
          ? null
          : <LayoutHandles>[
              for (final GeoHandles handle in handles)
                (
                  incoming: handle.incoming == null
                      ? null
                      : camera.toScreen(handle.incoming!),
                  outgoing: handle.outgoing == null
                      ? null
                      : camera.toScreen(handle.outgoing!),
                ),
            ],
      closed: outline.closed,
    );

    // Satellite-free raster tiles are busy: woodland, buildings and the road
    // itself all compete with a thin dark line. The halo underneath is what
    // keeps the layout legible over any of them without resorting to a
    // colour that means something else in this app.
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width + 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = halo.withValues(alpha: 0.7),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = stroke,
      );

    final GeoSegment? start = outline.startLine;
    if (start == null) return;

    // Drawn last and in the accent, same as the row icon, so the one place a
    // lap begins reads the same wherever the layout is shown.
    canvas.drawLine(
      camera.toScreen(start.a),
      camera.toScreen(start.b),
      Paint()
        ..strokeWidth = _width + 1
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
  }

  @override
  bool shouldRepaint(_TrackMapOverlayPainter oldDelegate) =>
      !identical(oldDelegate.outline, outline) ||
      oldDelegate.camera != camera ||
      oldDelegate.stroke != stroke ||
      oldDelegate.halo != halo ||
      oldDelegate.accent != accent;
}
