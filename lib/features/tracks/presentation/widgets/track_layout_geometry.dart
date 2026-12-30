import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_geometry.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/measurements.dart';
import '../../../../core/units/track_projection.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../services/database/stored_track.dart';

/// Which source a layout drawing came from.
///
/// Roughly half the seeded configurations have no driving line, so the corner
/// fallback is not an edge case — it is the other half of the catalog.
enum TrackLayoutSource { drivingLine, corners }

/// Bézier control handles for one vertex, already normalised.
typedef LayoutHandles = ({Offset? incoming, Offset? outgoing});

/// The same handles before any projection.
typedef GeoHandles = ({GeoPoint? incoming, GeoPoint? outgoing});

/// A track layout in degrees, as the geometry columns store it.
///
/// The step before any drawing decision: which of a configuration's columns
/// describes its shape, and what that shape is on the earth. Both the icon —
/// which normalises into its own box — and the map overlay — which has to land
/// on the same coordinates as the tiles underneath — start here, so "driving
/// line, else corners" is decided once rather than twice.
@immutable
class TrackOutline {
  const TrackOutline._({
    required this.vertices,
    required this.closed,
    required this.source,
    required this.bounds,
    this.handles,
    this.startLine,
    this.startLineTravel,
  });

  /// Resolves the best available geometry for [config], or null when there is
  /// nothing drawable.
  static TrackOutline? resolve(StoredTrackConfig config) {
    final GeoSegment? startLine = TrackGeometry.parseSegment(
      config.startLine ?? config.finishLine,
    );

    final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
    if (path != null) {
      return _build(
        vertices: path.vertices,
        handles: <GeoHandles>[
          for (final TrackPathPoint p in path.points)
            (incoming: p.incoming, outgoing: p.outgoing),
        ],
        closed: path.closed,
        source: TrackLayoutSource.drivingLine,
        startLine: startLine,
        // Only a driving line knows this. Corner apexes are a shape, and the
        // order they were seeded in is not a claim about which way anyone
        // drives.
        startLineTravel: startLine == null
            ? null
            : _travelThrough(
                line: startLine,
                vertices: path.vertices,
                closed: path.closed,
              ),
      );
    }

    final List<GeoPoint> corners = TrackGeometry.parsePoints(config.corners);
    if (corners.length >= 3) {
      // Corner apexes describe a circuit; joining the last back to the first
      // is the only sensible reading of them.
      return _build(
        vertices: corners,
        closed: true,
        source: TrackLayoutSource.corners,
        startLine: startLine,
      );
    }

    return null;
  }

  static TrackOutline? _build({
    required List<GeoPoint> vertices,
    required bool closed,
    required TrackLayoutSource source,
    List<GeoHandles>? handles,
    GeoSegment? startLine,
    GeoSegment? startLineTravel,
  }) {
    if (vertices.length < 2) return null;

    final GeoBounds? bounds = GeoBounds.fromPoints(vertices);
    // Every vertex in the same place: nothing to draw and nothing to frame.
    if (bounds == null) return null;

    return TrackOutline._(
      vertices: vertices,
      handles: handles,
      closed: closed,
      source: source,
      bounds: bounds,
      startLine: startLine,
      startLineTravel: startLineTravel,
    );
  }

  /// The chord of the driving line that runs through [line], in driven order.
  ///
  /// This is where the start line's direction actually comes from. The two
  /// endpoints of the line itself carry none: whichever post the author tapped
  /// first is an accident of authoring, and reading a direction out of it is a
  /// coin toss. A lap is not — it was recorded in the order it was driven —
  /// so the segment of it that passes through the line says which way, and the
  /// backfill puts one there after the first completed lap.
  ///
  /// Crossing chord first; failing that, the chord that passes closest to the
  /// line. The line is metres long and a decimated lap keeps only the vertices
  /// a corner needs, so a chord that ought to cross can miss it by more than
  /// the line's own length — and near the line, direction of travel and
  /// direction through it are the same thing.
  static GeoSegment? _travelThrough({
    required GeoSegment line,
    required List<GeoPoint> vertices,
    required bool closed,
  }) {
    final GeoPoint midpoint = line.midpoint;
    final int segments = closed ? vertices.length : vertices.length - 1;

    GeoSegment? nearest;
    double nearestMetres = double.infinity;

    for (int i = 0; i < segments; i++) {
      final GeoPoint from = vertices[i];
      final GeoPoint to = vertices[(i + 1) % vertices.length];

      if (segmentCrossing(a: from, b: to, c: line.a, d: line.b) != null) {
        return GeoSegment(a: from, b: to);
      }

      final Distance gap = distanceToSegment(point: midpoint, a: from, b: to);
      if (gap.metres < nearestMetres) {
        nearestMetres = gap.metres;
        nearest = GeoSegment(a: from, b: to);
      }
    }

    return nearest;
  }

  final List<GeoPoint> vertices;

  /// One entry per vertex when the source had curvature, otherwise null and
  /// the path is drawn straight-sided.
  final List<GeoHandles>? handles;

  /// True for circuits, false for hill climbs and point-to-point stages.
  final bool closed;

  final TrackLayoutSource source;

  /// The box the layout occupies — what a map frames itself on.
  final GeoBounds bounds;

  /// The start/finish line. Null when absent.
  final GeoSegment? startLine;

  /// A driving-line chord through [startLine], pointing the way it was driven,
  /// or null when the layout has no lap behind it yet. See [_travelThrough].
  final GeoSegment? startLineTravel;
}

/// A track layout resolved into drawable geometry, independent of paint size.
///
/// Every coordinate is normalised into a 0..1 box with the aspect ratio
/// preserved and the shape centred, so a painter only has to scale by the box
/// it was given. Building this is the expensive half of drawing a layout, so
/// it is done once per configuration and reused across repaints and scroll
/// frames — see `TrackLayoutMark`.
@immutable
class TrackLayoutGeometry {
  const TrackLayoutGeometry._({
    required this.points,
    required this.closed,
    required this.source,
    required this.projection,
    this.handles,
    this.startLine,
  });

  /// Resolves and normalises [config], or null when there is nothing drawable.
  static TrackLayoutGeometry? resolve(StoredTrackConfig config) {
    final TrackOutline? outline = TrackOutline.resolve(config);
    if (outline == null) return null;

    final TrackProjection? projection = TrackProjection.forPoints(
      outline.vertices,
    );
    if (projection == null) return null;

    final List<GeoHandles>? handles = outline.handles;
    final GeoSegment? startLine = outline.startLine;

    return TrackLayoutGeometry._(
      points: <Offset>[
        for (final GeoPoint v in outline.vertices) projection.project(v),
      ],
      handles: handles == null
          ? null
          : <LayoutHandles>[
              for (final GeoHandles handle in handles)
                (
                  incoming: handle.incoming == null
                      ? null
                      : projection.project(handle.incoming!),
                  outgoing: handle.outgoing == null
                      ? null
                      : projection.project(handle.outgoing!),
                ),
            ],
      closed: outline.closed,
      source: outline.source,
      projection: projection,
      startLine: startLine == null
          ? null
          : (projection.project(startLine.a), projection.project(startLine.b)),
    );
  }

  /// Vertices in 0..1, y already flipped into screen space.
  final List<Offset> points;

  /// One entry per vertex when the source had curvature, otherwise null and
  /// the path is drawn straight-sided.
  final List<LayoutHandles>? handles;

  /// True for circuits, false for hill climbs and point-to-point stages.
  final bool closed;

  final TrackLayoutSource source;

  /// How [points] were normalised, for placing something else on the outline.
  final TrackProjection projection;

  /// The start/finish line, normalised the same way. Null when absent.
  final (Offset, Offset)? startLine;
}

/// Builds the outline through already-projected points.
///
/// Shared by the icon and the map overlay: the two work in different spaces —
/// a normalised box and a live camera — but the curve between two vertices is
/// the same curve, and it is easier to trust one implementation of it than to
/// keep two in step.
Path buildLayoutPath({
  required List<Offset> points,
  required List<LayoutHandles>? handles,
  required bool closed,
}) {
  final Path path = Path()..moveTo(points.first.dx, points.first.dy);

  final int segments = closed ? points.length : points.length - 1;
  for (int i = 0; i < segments; i++) {
    final int next = (i + 1) % points.length;
    final Offset end = points[next];

    // The handle leaving this vertex and the one arriving at the next are a
    // cubic segment; without either, a straight line says the same thing.
    final Offset? outgoing = handles?[i].outgoing;
    final Offset? incoming = handles?[next].incoming;

    if (outgoing == null || incoming == null) {
      path.lineTo(end.dx, end.dy);
      continue;
    }

    path.cubicTo(
      outgoing.dx,
      outgoing.dy,
      incoming.dx,
      incoming.dy,
      end.dx,
      end.dy,
    );
  }

  if (closed) path.close();
  return path;
}
