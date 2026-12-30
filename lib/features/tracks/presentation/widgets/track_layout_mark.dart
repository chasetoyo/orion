import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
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
    this.height,
    this.color,
    this.strokeWidth,
    this.padding,
    this.dot,
    this.dotRing,
    this.marker,
    this.markerColor,
    super.key,
  });

  /// A dot where the outline starts, for a hero-sized mark.
  final Color? dot;

  /// What the mark sits on, to part a dot from the line under it.
  final Color? dotRing;

  /// A place on the track to point out, moved onto the outline.
  final GeoPoint? marker;

  /// Null draws [marker] in the accent.
  final Color? markerColor;

  /// Null renders the not-driven-yet ring.
  final StoredTrackConfig? config;

  /// The box's width; also its height unless [height] says otherwise.
  final double size;

  /// A box shorter than it is wide — a list row's 56×40 — where the outline
  /// is fitted with its proportions kept.
  final double? height;
  final Color? color;

  /// Line weight in logical pixels. Defaults to a fraction of the box.
  final double? strokeWidth;

  /// Space kept clear inside the box. Defaults to a fraction of it.
  final double? padding;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final StoredTrackConfig? source = config;
    final TrackLayoutGeometry? geometry = source == null
        ? null
        : _cache.of(source);

    return RepaintBoundary(
      child: CustomPaint(
        size: Size(size, height ?? size),
        painter: _TrackLayoutPainter(
          geometry: geometry,
          stroke: color ?? palette.ink,
          pending: palette.inkMuted,
          strokeWidth: strokeWidth,
          padding: padding,
          dot: dot,
          dotRing: dotRing,
          marker: marker,
          markerColor: markerColor ?? palette.accent,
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
    this.strokeWidth,
    this.padding,
    required this.markerColor,
    this.dot,
    this.dotRing,
    this.marker,
  });

  final Color? dot;
  final Color? dotRing;
  final GeoPoint? marker;
  final Color markerColor;
  final TrackLayoutGeometry? geometry;
  final Color stroke;
  final double? strokeWidth;
  final double? padding;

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
    final double inset = padding ?? size.shortestSide * 0.12;
    // Fitted to the outline's own bounds rather than to the unit square, so a
    // long, flat circuit fills a wide row box instead of floating in it.
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = -double.infinity;
    double maxY = -double.infinity;
    for (final Offset p in layout.points) {
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx);
      maxY = math.max(maxY, p.dy);
    }
    final double spanX = math.max(maxX - minX, 1e-6);
    final double spanY = math.max(maxY - minY, 1e-6);
    final double scale = math.min(
      (size.width - inset * 2) / spanX,
      (size.height - inset * 2) / spanY,
    );
    final Offset origin = Offset(
      (size.width - spanX * scale) / 2,
      (size.height - spanY * scale) / 2,
    );
    Offset toCanvas(Offset normalised) => Offset(
      origin.dx + (normalised.dx - minX) * scale,
      origin.dy + (normalised.dy - minY) * scale,
    );

    final Path outline = buildLayoutPath(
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
    );
    final double line = strokeWidth ?? size.shortestSide * 0.03;
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        // Thin enough that a hairpin stays a hairpin. At the old weight a
        // 44pt mark drew a 3.3pt line, and any two corners closer together
        // than that merged into one blob — the mark went bold at the cost of
        // the detail that makes one circuit recognisable from another.
        ..strokeWidth = strokeWidth ?? size.shortestSide * 0.03
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = stroke,
    );
    if (dot case final Color mark when layout.points.isNotEmpty) {
      _dot(canvas, toCanvas(layout.points.first), line * 1.5, mark);
    }
    if (marker case final GeoPoint place) {
      _dot(
        canvas,
        _onto(outline, toCanvas(layout.projection.project(place))),
        line * 1.8,
        markerColor,
      );
    }

    // No start line. At this size the tick is a couple of pixels of accent
    // laid across the outline, which reads as a defect in the shape rather
    // than as a marker — and the mark's whole job here is to make one circuit
    // recognisable from another, which the outline alone does.
    // `TrackLayoutOutline` still carries it, for the map, where there is room
    // for it to mean something.
  }

  void _dot(Canvas canvas, Offset at, double radius, Color color) {
    if (dotRing case final Color ring) {
      canvas.drawCircle(at, radius + 2, Paint()..color = ring);
    }
    canvas.drawCircle(at, radius, Paint()..color = color);
  }

  /// The point of [outline] nearest [place]. A car is a few metres off the
  /// sampled line, and an outline joined up from corner apexes cuts further
  /// inside, so a bare fix would float beside the track.
  static Offset _onto(Path outline, Offset place) {
    Offset nearest = place;
    double best = double.infinity;
    for (final PathMetric metric in outline.computeMetrics()) {
      for (double at = 0; at <= metric.length; at++) {
        final Offset? point = metric.getTangentForOffset(at)?.position;
        if (point == null) continue;
        final double gap = (point - place).distanceSquared;
        if (gap >= best) continue;
        best = gap;
        nearest = point;
      }
    }
    return nearest;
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
        width: extent * 0.559 * (size.width / size.height).clamp(1.0, 1.6),
        height: extent * 0.45,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth ?? extent * 0.06
        ..color = pending,
    );
  }

  @override
  bool shouldRepaint(_TrackLayoutPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.stroke != stroke ||
      oldDelegate.pending != pending ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.padding != padding ||
      oldDelegate.dot != dot ||
      oldDelegate.dotRing != dotRing ||
      oldDelegate.marker != marker ||
      oldDelegate.markerColor != markerColor;
}
