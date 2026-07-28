import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/units/geo_point.dart';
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
    this.handles,
    this.startLine,
  });

  /// Vertices in 0..1, y already flipped into screen space.
  final List<Offset> points;

  /// One entry per vertex when the source had curvature, otherwise null and
  /// the path is drawn straight-sided.
  final List<LayoutHandles>? handles;

  /// True for circuits, false for hill climbs and point-to-point stages.
  final bool closed;

  final TrackLayoutSource source;

  /// The start/finish line, normalised the same way. Null when absent.
  final (Offset, Offset)? startLine;

  /// Resolves the best available geometry for [config], or null when there is
  /// nothing drawable.
  static TrackLayoutGeometry? resolve(StoredTrackConfig config) {
    final GeoSegment? startLine = TrackGeometry.parseSegment(
      config.startLine ?? config.finishLine,
    );

    final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
    if (path != null) {
      return _build(
        vertices: path.vertices,
        incoming: <GeoPoint?>[
          for (final TrackPathPoint p in path.points) p.incoming,
        ],
        outgoing: <GeoPoint?>[
          for (final TrackPathPoint p in path.points) p.outgoing,
        ],
        closed: path.closed,
        source: TrackLayoutSource.drivingLine,
        startLine: startLine,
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

  static TrackLayoutGeometry? _build({
    required List<GeoPoint> vertices,
    required bool closed,
    required TrackLayoutSource source,
    List<GeoPoint?>? incoming,
    List<GeoPoint?>? outgoing,
    GeoSegment? startLine,
  }) {
    if (vertices.length < 2) return null;

    final TrackProjection? projection = TrackProjection.forPoints(vertices);
    if (projection == null) return null;

    return TrackLayoutGeometry._(
      points: <Offset>[
        for (final GeoPoint v in vertices) projection.project(v),
      ],
      handles: incoming == null || outgoing == null
          ? null
          : <LayoutHandles>[
              for (int i = 0; i < vertices.length; i++)
                (
                  incoming: incoming[i] == null
                      ? null
                      : projection.project(incoming[i]!),
                  outgoing: outgoing[i] == null
                      ? null
                      : projection.project(outgoing[i]!),
                ),
            ],
      closed: closed,
      source: source,
      startLine: startLine == null
          ? null
          : (projection.project(startLine.a), projection.project(startLine.b)),
    );
  }
}
