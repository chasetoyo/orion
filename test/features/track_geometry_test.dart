import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/presentation/widgets/track_layout_geometry.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/stored_track.dart';

import '../support/track_fixtures.dart';

StoredTrackConfig _config({
  Object? drivingLine,
  Object? corners,
  Object? startLine,
}) {
  return StoredTrackConfig(
    id: 'config-1',
    trackId: 'track-1',
    name: 'Club',
    isDefault: true,
    official: true,
    sampleDrivingLine: drivingLine == null ? null : jsonEncode(drivingLine),
    corners: corners == null ? null : jsonEncode(corners),
    startLine: startLine == null ? null : jsonEncode(startLine),
  );
}

void main() {
  group('TrackGeometry.parseSegment', () {
    test('reads a flat four-number array', () {
      final GeoSegment? segment = TrackGeometry.parseSegment(startLineJson);

      expect(segment, isNotNull);
      expect(segment!.a.latitude, closeTo(39.23519, 0.00001));
      expect(segment.b.longitude, closeTo(-77.96918, 0.00001));
    });

    test('reads the same array as a JSON string', () {
      // The database hands geometry back as text; HTTP hands it back decoded.
      expect(TrackGeometry.parseSegment(jsonEncode(startLineJson)), isNotNull);
    });

    test('returns null rather than throwing on a bad shape', () {
      expect(TrackGeometry.parseSegment(null), isNull);
      expect(TrackGeometry.parseSegment('not json'), isNull);
      expect(TrackGeometry.parseSegment(<double>[1, 2]), isNull);
      expect(TrackGeometry.parseSegment(<String, Object?>{}), isNull);
      expect(TrackGeometry.parseSegment(<Object?>['a', 'b', 'c', 'd']), isNull);
    });
  });

  group('TrackGeometry.parseSegments', () {
    test('reads a list of segments', () {
      expect(TrackGeometry.parseSegments(splitLinesJson), hasLength(2));
    });

    test('drops only the entries that do not parse', () {
      final List<GeoSegment> segments = TrackGeometry.parseSegments(<Object?>[
        splitLinesJson.first,
        <double>[1, 2],
      ]);

      expect(segments, hasLength(1));
    });
  });

  group('TrackGeometry.parsePoints', () {
    test('reads corner apexes', () {
      final List<GeoPoint> corners = TrackGeometry.parsePoints(cornersJson);

      expect(corners, hasLength(5));
      expect(corners.first.latitude, closeTo(39.23088, 0.00001));
    });

    test('is empty for anything else', () {
      expect(TrackGeometry.parsePoints(null), isEmpty);
      expect(TrackGeometry.parsePoints(<String, Object?>{}), isEmpty);
    });
  });

  group('TrackGeometry.parsePath', () {
    test('reads the racing line with its Bezier handles', () {
      final TrackPath? path = TrackGeometry.parsePath(sampleDrivingLineJson);

      expect(path, isNotNull);
      expect(path!.closed, isTrue);
      expect(path.points, hasLength(4));
      expect(path.points.first.incoming, isNotNull);
      expect(path.points.first.outgoing, isNotNull);
    });

    test('tolerates points without handles', () {
      final TrackPath? path = TrackGeometry.parsePath(<String, Object?>{
        'points': <Map<String, Object?>>[
          <String, Object?>{'lat': 1.0, 'lng': 2.0},
          <String, Object?>{'lat': 1.1, 'lng': 2.1},
        ],
        'closed': false,
      });

      expect(path, isNotNull);
      expect(path!.points.first.incoming, isNull);
      expect(path.closed, isFalse);
    });

    test('returns null when there is nothing drawable', () {
      expect(TrackGeometry.parsePath(null), isNull);
      expect(TrackGeometry.parsePath('garbage'), isNull);
      expect(
        TrackGeometry.parsePath(<String, Object?>{'points': <Object?>[]}),
        isNull,
      );
      // A single point describes no path.
      expect(
        TrackGeometry.parsePath(<String, Object?>{
          'points': <Map<String, Object?>>[
            <String, Object?>{'lat': 1.0, 'lng': 2.0},
          ],
        }),
        isNull,
      );
    });
  });

  group('TrackLayoutGeometry', () {
    test('prefers the driving line when there is one', () {
      final TrackLayoutGeometry? layout = TrackLayoutGeometry.resolve(
        _config(drivingLine: sampleDrivingLineJson, corners: cornersJson),
      );

      expect(layout, isNotNull);
      expect(layout!.source, TrackLayoutSource.drivingLine);
      expect(layout.handles, isNotNull);
    });

    test('falls back to corners — half the catalog has no driving line', () {
      final TrackLayoutGeometry? layout = TrackLayoutGeometry.resolve(
        _config(corners: cornersJson),
      );

      expect(layout, isNotNull);
      expect(layout!.source, TrackLayoutSource.corners);
      expect(layout.handles, isNull);
      // Corner apexes describe a circuit, so the ring is closed.
      expect(layout.closed, isTrue);
    });

    test('is null when there is no usable geometry at all', () {
      expect(TrackLayoutGeometry.resolve(_config()), isNull);
      // Two corners do not make a shape.
      expect(
        TrackLayoutGeometry.resolve(
          _config(
            corners: <List<double>>[
              <double>[1, 2],
              <double>[3, 4],
            ],
          ),
        ),
        isNull,
      );
    });

    test('normalises every vertex into the unit box', () {
      final TrackLayoutGeometry layout = TrackLayoutGeometry.resolve(
        _config(drivingLine: sampleDrivingLineJson),
      )!;

      for (final Offset point in layout.points) {
        expect(point.dx, inInclusiveRange(0, 1));
        expect(point.dy, inInclusiveRange(0, 1));
      }
    });

    test('preserves aspect ratio instead of stretching to fill', () {
      // A shape twice as wide as it is tall, at the equator where the
      // longitude correction is 1.
      final TrackLayoutGeometry layout = TrackLayoutGeometry.resolve(
        _config(
          corners: <List<double>>[
            <double>[0.0, 0.0],
            <double>[0.0, 2.0],
            <double>[1.0, 2.0],
            <double>[1.0, 0.0],
          ],
        ),
      )!;

      final double width = _span(layout.points, (Offset o) => o.dx);
      final double height = _span(layout.points, (Offset o) => o.dy);

      expect(width, closeTo(1.0, 0.001), reason: 'long axis fills the box');
      expect(height, closeTo(0.5, 0.001), reason: 'short axis keeps its ratio');
    });

    test('centres the short axis', () {
      final TrackLayoutGeometry layout = TrackLayoutGeometry.resolve(
        _config(
          corners: <List<double>>[
            <double>[0.0, 0.0],
            <double>[0.0, 2.0],
            <double>[1.0, 2.0],
            <double>[1.0, 0.0],
          ],
        ),
      )!;

      final double minY = layout.points
          .map((Offset o) => o.dy)
          .reduce((double a, double b) => a < b ? a : b);
      expect(minY, closeTo(0.25, 0.001));
    });

    test('corrects longitude for latitude', () {
      // The same degree box at 60° north is half as wide on the ground, so the
      // drawing must be taller than it is wide.
      final TrackLayoutGeometry layout = TrackLayoutGeometry.resolve(
        _config(
          corners: <List<double>>[
            <double>[60.0, 0.0],
            <double>[60.0, 1.0],
            <double>[61.0, 1.0],
            <double>[61.0, 0.0],
          ],
        ),
      )!;

      final double width = _span(layout.points, (Offset o) => o.dx);
      final double height = _span(layout.points, (Offset o) => o.dy);
      expect(width, lessThan(height));
      expect(width, closeTo(0.5, 0.02));
    });

    test('survives geometry with no extent', () {
      expect(
        TrackLayoutGeometry.resolve(
          _config(
            corners: <List<double>>[
              <double>[1, 1],
              <double>[1, 1],
              <double>[1, 1],
            ],
          ),
        ),
        isNull,
      );
    });

    test('carries the start line through the same projection', () {
      final TrackLayoutGeometry layout = TrackLayoutGeometry.resolve(
        _config(drivingLine: sampleDrivingLineJson, startLine: startLineJson),
      )!;

      expect(layout.startLine, isNotNull);
    });
  });
}

double _span(List<Offset> points, double Function(Offset) axis) {
  final Iterable<double> values = points.map(axis);
  return values.reduce((double a, double b) => a > b ? a : b) -
      values.reduce((double a, double b) => a < b ? a : b);
}
