import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../services/database/stored_track.dart';
import 'track_layout_geometry.dart';

/// [TrackLayoutMark] at a fixed square size, for list rows.
///
/// No fill and no border: the outline sits directly on the card. What the
/// square buys is height — a row puts this against the card's leading edge
/// with the card's padding taken off that side, so the tile is the tallest
/// thing in the row and sets how tall the card is.
class TrackLayoutTile extends StatelessWidget {
  const TrackLayoutTile({required this.config, required this.size, super.key});

  /// Null renders [TrackLayoutMark]'s not-driven-yet ring — a track with no
  /// shape yet keeps the row's rhythm.
  final StoredTrackConfig? config;

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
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

  /// Null renders the not-driven-yet ring.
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
          pending: palette.inkMuted,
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
    required this.pending,
  });

  final TrackLayoutGeometry? geometry;
  final Color stroke;

  /// The ring's ink. Muted rather than faint: a track waiting for its first
  /// lap is a normal state, and a mark that fades out reads as a failure to
  /// load something.
  final Color pending;

  @override
  void paint(Canvas canvas, Size size) {
    final TrackLayoutGeometry? layout = geometry;
    if (layout == null) {
      _paintNotDrivenYet(canvas, size);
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

  /// A configuration with no shape yet: a plain ring, in the muted ink.
  ///
  /// This is the state every track authored in the editor starts in, not an
  /// edge case — what is placed there is timing lines, and the outline only
  /// arrives once a lap has been driven and backfilled. So the mark has to
  /// read as *not driven yet* rather than as missing data. A ring says the
  /// track has no shape yet without pretending to describe one, and every
  /// undriven track looks the same on purpose: a dotted generic loop would be
  /// mistaken for the real outline, which is the one thing this must never
  /// claim. It fills itself in after the first session.
  void _paintNotDrivenYet(Canvas canvas, Size size) {
    final double extent = size.shortestSide;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: extent * 0.559,
        height: extent * 0.45,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = extent * 0.06
        ..color = pending,
    );
  }

  @override
  bool shouldRepaint(_TrackLayoutPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.stroke != stroke ||
      oldDelegate.pending != pending;
}
