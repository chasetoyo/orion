import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/database/stored_track.dart';
import 'track_layout_geometry.dart';

/// [TrackLayoutMark] in a recessed well, for lists.
///
/// A bare outline on a card reads as a scribble in the margin, and a column of
/// them reads as a column of scribbles. The well gives each circuit an edge to
/// sit inside, which is what makes the list scan. [AppPalette.canvas] inside a
/// surface is darker than whatever holds it in both themes, so "recessed"
/// means the same thing either way rather than being a light-mode trick.
class TrackLayoutTile extends StatelessWidget {
  const TrackLayoutTile({required this.config, required this.size, super.key})
    : leadingEdge = false;

  /// The well flush against the leading edge of a card, filling its full
  /// height: rounded on the outside to follow the card's corners, square on
  /// the inside, and with no border of its own — the card's border is already
  /// drawn along those three sides, and a second hairline a pixel inside it
  /// reads as a smudge rather than as an edge.
  ///
  /// The caller is responsible for [size] matching the card's height, which
  /// on a row whose text is shorter than the tile it does by construction.
  const TrackLayoutTile.leadingEdge({
    required this.config,
    required this.size,
    super.key,
  }) : leadingEdge = true;

  /// The card's inner radius: [AppRadii.lg] is the outside of the border, and
  /// the hairline takes a pixel of it before the fill starts.
  static const double _innerRadius = AppRadii.lg - 1;

  /// Null renders [TrackLayoutMark]'s placeholder, still in its well — a
  /// track whose geometry hasn't synced keeps the row's rhythm.
  final StoredTrackConfig? config;

  final double size;

  final bool leadingEdge;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.canvas,
        borderRadius: leadingEdge
            ? const BorderRadius.horizontal(left: Radius.circular(_innerRadius))
            : const BorderRadius.all(Radius.circular(AppRadii.md)),
        border: leadingEdge ? null : Border.all(color: palette.hairline),
      ),
      child: TrackLayoutMark(config: config, size: size),
    );
  }
}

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
    required this.faint,
  });

  final TrackLayoutGeometry? geometry;
  final Color stroke;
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
      buildLayoutPath(
        points: <Offset>[
          for (final Offset point in layout.points) toCanvas(point),
        ],
        handles: layout.handles == null
            ? null
            : <LayoutHandles>[
                for (final LayoutHandles handle in layout.handles!)
                  (
                    incoming: handle.incoming == null
                        ? null
                        : toCanvas(handle.incoming!),
                    outgoing: handle.outgoing == null
                        ? null
                        : toCanvas(handle.outgoing!),
                  ),
              ],
        closed: layout.closed,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        // Thin enough that a hairpin stays a hairpin. At the old weight a
        // 44pt mark drew a 3.3pt line, and any two corners closer together
        // than that merged into one blob — the mark went bold at the cost of
        // the detail that makes one circuit recognisable from another.
        ..strokeWidth = size.shortestSide * 0.03
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = stroke,
    );

    // No start line. At this size the tick is a couple of pixels of accent
    // laid across the outline, which reads as a defect in the shape rather
    // than as a marker — and the mark's whole job here is to make one circuit
    // recognisable from another, which the outline alone does.
    // `TrackLayoutOutline` still carries it, for the map, where there is room
    // for it to mean something.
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
      oldDelegate.faint != faint;
}
