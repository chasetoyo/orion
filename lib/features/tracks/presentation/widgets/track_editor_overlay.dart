import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/track_editor_controller.dart';

/// The marks a driver has placed, drawn over the tiles.
///
/// Painted rather than assembled from positioned widgets: a circuit can carry
/// forty apexes, and forty `Positioned` children rebuilt on every frame of a
/// pinch is the difference between a map that tracks the finger and one that
/// stutters.
class TrackEditorOverlay extends StatelessWidget {
  const TrackEditorOverlay({
    required this.draft,
    required this.camera,
    super.key,
  });

  final TrackDraft draft;
  final MapCamera camera;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return CustomPaint(
      size: Size.infinite,
      painter: _EditorPainter(
        draft: draft,
        camera: camera,
        start: palette.accent,
        corner: palette.ink,
        split: palette.inkMuted,
        halo: palette.canvas,
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter({
    required this.draft,
    required this.camera,
    required this.start,
    required this.corner,
    required this.split,
    required this.halo,
  });

  final TrackDraft draft;
  final MapCamera camera;
  final Color start;
  final Color corner;
  final Color split;

  /// Drawn under every mark. Satellite and street tiles are busy enough that a
  /// thin coloured line disappears into them; a contrasting outline is what
  /// keeps a start line readable over both.
  final Color halo;

  static const double _lineWidth = 4;
  static const double _cornerRadius = 6;

  @override
  void paint(Canvas canvas, Size size) {
    for (final GeoSegment segment in draft.splitLines) {
      _line(canvas, segment, split);
    }
    if (draft.startLine case final GeoSegment line) {
      _line(canvas, line, start);
    }
    for (final GeoPoint apex in draft.corners) {
      _dot(canvas, apex, corner);
    }
    // The half-placed post, so the driver can see the tap landed and what the
    // next one will connect to.
    if (draft.pendingPost case final GeoPoint post) {
      _dot(canvas, post, start, hollow: true);
    }
  }

  void _line(Canvas canvas, GeoSegment segment, Color colour) {
    final Offset a = camera.toScreen(segment.a);
    final Offset b = camera.toScreen(segment.b);
    canvas
      ..drawLine(
        a,
        b,
        Paint()
          ..color = halo
          ..strokeWidth = _lineWidth + 3
          ..strokeCap = StrokeCap.round,
      )
      ..drawLine(
        a,
        b,
        Paint()
          ..color = colour
          ..strokeWidth = _lineWidth
          ..strokeCap = StrokeCap.round,
      );
  }

  void _dot(
    Canvas canvas,
    GeoPoint point,
    Color colour, {
    bool hollow = false,
  }) {
    final Offset at = camera.toScreen(point);
    canvas
      ..drawCircle(at, _cornerRadius + 1.5, Paint()..color = halo)
      ..drawCircle(
        at,
        _cornerRadius,
        Paint()
          ..color = colour
          ..style = hollow ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool shouldRepaint(_EditorPainter oldDelegate) =>
      oldDelegate.draft != draft ||
      oldDelegate.camera != camera ||
      oldDelegate.start != start ||
      oldDelegate.corner != corner ||
      oldDelegate.split != split ||
      oldDelegate.halo != halo;
}
