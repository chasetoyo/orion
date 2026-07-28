import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../services/database/stored_track.dart';
import 'track_layout_geometry.dart';

/// A drawn circuit outline.
///
/// The layout comes from the configuration's own geometry — the sampled racing
/// line where there is one, the corner apexes otherwise — rather than from a
/// downloaded image. That keeps it available offline, correct in both themes,
/// crisp at any size, and free of any asset pipeline.
class TrackLayoutMark extends StatelessWidget {
  const TrackLayoutMark({
    required this.config,
    required this.size,
    this.color,
    super.key,
  });

  /// Null renders the placeholder — a track with no usable geometry.
  final StoredTrackConfig? config;

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final StoredTrackConfig? source = config;
    final TrackLayoutGeometry? geometry = source == null
        ? null
        : _cache.of(source);

    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _TrackLayoutPainter(
          geometry: geometry,
          stroke: color ?? palette.ink,
          accent: palette.accent,
          faint: palette.inkFaint,
        ),
      ),
    );
  }

  /// Resolved geometry, keyed by configuration id.
  ///
  /// Projecting a couple of dozen Bézier points is cheap once and wasteful
  /// sixty times a second, which is what an unmemoised painter would do while
  /// the list is being flung.
  static final _GeometryCache _cache = _GeometryCache();
}

class _GeometryCache {
  /// Bounded so a long scroll through hundreds of circuits can't grow without
  /// limit. Well past what fits on screen, so scrolling back never re-projects.
  static const int _maxEntries = 120;

  final Map<String, TrackLayoutGeometry?> _entries =
      <String, TrackLayoutGeometry?>{};

  TrackLayoutGeometry? of(StoredTrackConfig config) {
    if (_entries.containsKey(config.id)) return _entries[config.id];

    if (_entries.length >= _maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    final TrackLayoutGeometry? resolved = TrackLayoutGeometry.resolve(config);
    _entries[config.id] = resolved;
    return resolved;
  }
}

class _TrackLayoutPainter extends CustomPainter {
  const _TrackLayoutPainter({
    required this.geometry,
    required this.stroke,
    required this.accent,
    required this.faint,
  });

  final TrackLayoutGeometry? geometry;
  final Color stroke;
  final Color accent;
  final Color faint;

  @override
  void paint(Canvas canvas, Size size) {
    final TrackLayoutGeometry? layout = geometry;
    if (layout == null) {
      _paintPlaceholder(canvas, size);
      return;
    }

    // Padding keeps the stroke inside the box, and absorbs Bézier handles that
    // bow slightly past the vertices.
    final double inset = size.shortestSide * 0.12;
    final double extent = size.shortestSide - inset * 2;
    Offset toCanvas(Offset normalised) =>
        Offset(inset + normalised.dx * extent, inset + normalised.dy * extent);

    canvas.drawPath(
      _buildPath(layout, toCanvas),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = stroke,
    );

    final (Offset, Offset)? start = layout.startLine;
    if (start != null) {
      canvas.drawLine(
        toCanvas(start.$1),
        toCanvas(start.$2),
        Paint()
          ..strokeWidth = size.shortestSide * 0.055
          ..strokeCap = StrokeCap.square
          ..color = accent,
      );
    }
  }

  Path _buildPath(
    TrackLayoutGeometry layout,
    Offset Function(Offset) toCanvas,
  ) {
    final List<Offset> points = layout.points;
    final List<LayoutHandles>? handles = layout.handles;
    final Offset start = toCanvas(points.first);
    final Path path = Path()..moveTo(start.dx, start.dy);

    final int segments = layout.closed ? points.length : points.length - 1;
    for (int i = 0; i < segments; i++) {
      final int next = (i + 1) % points.length;
      final Offset end = toCanvas(points[next]);

      // The handle leaving this vertex and the one arriving at the next are a
      // cubic segment; without either, a straight line says the same thing.
      final Offset? outgoing = handles?[i].outgoing;
      final Offset? incoming = handles?[next].incoming;

      if (outgoing == null || incoming == null) {
        path.lineTo(end.dx, end.dy);
        continue;
      }

      final Offset control1 = toCanvas(outgoing);
      final Offset control2 = toCanvas(incoming);
      path.cubicTo(
        control1.dx,
        control1.dy,
        control2.dx,
        control2.dy,
        end.dx,
        end.dy,
      );
    }

    if (layout.closed) path.close();
    return path;
  }

  /// Shown when a configuration has no geometry at all: a neutral loop, so the
  /// row keeps its rhythm instead of leaving a hole.
  void _paintPlaceholder(Canvas canvas, Size size) {
    final double inset = size.shortestSide * 0.22;
    canvas.drawOval(
      Rect.fromLTWH(
        inset,
        inset * 1.25,
        size.width - inset * 2,
        size.height - inset * 2.5,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.06
        ..color = faint,
    );
  }

  @override
  bool shouldRepaint(_TrackLayoutPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.stroke != stroke ||
      oldDelegate.accent != accent ||
      oldDelegate.faint != faint;
}
