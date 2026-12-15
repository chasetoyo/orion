import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import 'timing_line_marks.dart';
import 'track_layout_geometry.dart';

/// A layout laid over the map at the coordinates it actually occupies.
///
/// Two modes, and the second is the one a freshly authored track lands in.
/// A driven configuration has an outline — the sampled driving line, or the
/// corner apexes of a seeded circuit — and that gets drawn with its timing
/// lines on top. A track someone placed this morning has no outline at all
/// until its first lap is backfilled, and drawing nothing would be a lie: the
/// start line and the splits *are* the track, so they are drawn on their own,
/// in the same forms, over the same tiles.
///
/// The start line's arrow comes from the outline, not from the line: a driving
/// line is a lap in the order it was driven, and the chord of it that runs
/// through the start line is the only honest statement of which way a lap
/// goes. A layout with no lap behind it gets a plain solid line instead.
///
/// Nothing here is normalised — every vertex goes through the camera, so the
/// geometry sits on the tarmac in the tiles underneath rather than beside it.
/// Zooming in far enough is the check: the line should follow the road.
class TrackMapOverlay extends StatelessWidget {
  const TrackMapOverlay({
    required this.camera,
    this.outline,
    this.startLine,
    this.finishLine,
    this.splitLines = const <GeoSegment>[],
    super.key,
  });

  /// The drawn shape, or null when the layout has not been driven yet.
  final TrackOutline? outline;

  final GeoSegment? startLine;
  final GeoSegment? finishLine;
  final List<GeoSegment> splitLines;

  final MapCamera camera;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RepaintBoundary(
      child: CustomPaint(
        painter: _TrackMapOverlayPainter(
          outline: outline,
          startLine: startLine,
          finishLine: finishLine,
          splitLines: splitLines,
          camera: camera,
          stroke: palette.ink,
          halo: palette.canvas,
          marks: TimingLinePainter(
            accent: palette.accent,
            muted: palette.inkMuted,
            halo: palette.canvas,
            onAccent: palette.onAccent,
            numberStyle: context.typography.labelSmall!.copyWith(
              color: palette.onAccent,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackMapOverlayPainter extends CustomPainter {
  const _TrackMapOverlayPainter({
    required this.outline,
    required this.startLine,
    required this.finishLine,
    required this.splitLines,
    required this.camera,
    required this.stroke,
    required this.halo,
    required this.marks,
  });

  final TrackOutline? outline;
  final GeoSegment? startLine;
  final GeoSegment? finishLine;
  final List<GeoSegment> splitLines;
  final MapCamera camera;
  final Color stroke;
  final Color halo;
  final TimingLinePainter marks;

  /// Wide enough to read as the racing line at a glance, narrow enough that
  /// at street zoom it doesn't swallow the road it is tracing.
  static const double _width = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (outline case final TrackOutline shape) _outline(canvas, shape);

    // Through the same camera as the lines themselves, so the painter compares
    // two vectors in one space and no one has to reason about which way
    // latitude runs once it is on a screen.
    final GeoSegment? chord = outline?.startLineTravel;
    final Offset? travel = chord == null
        ? null
        : camera.toScreen(chord.b) - camera.toScreen(chord.a);

    // Posts are not drawn: there is nothing to grab here, and two dots per
    // line at map scale would read as a route through them.
    for (final ({GeoSegment segment, TimingLineKind kind, int? number}) line
        in timingLinesOf(
          startLine: startLine,
          finishLine: finishLine,
          splitLines: splitLines,
        )) {
      marks.line(
        canvas,
        camera.toScreen(line.segment.a),
        camera.toScreen(line.segment.b),
        kind: line.kind,
        number: line.number,
        withPosts: false,
        travel: line.kind == TimingLineKind.start ? travel : null,
      );
    }
  }

  void _outline(Canvas canvas, TrackOutline outline) {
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
  }

  @override
  bool shouldRepaint(_TrackMapOverlayPainter oldDelegate) =>
      !identical(oldDelegate.outline, outline) ||
      oldDelegate.startLine != startLine ||
      oldDelegate.finishLine != finishLine ||
      !listEquals(oldDelegate.splitLines, splitLines) ||
      oldDelegate.camera != camera ||
      oldDelegate.stroke != stroke ||
      oldDelegate.halo != halo ||
      oldDelegate.marks != marks;
}
