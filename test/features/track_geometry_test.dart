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

    test('a line with no closed key is a loop, as an import writes it', () {
      final TrackPath? path = TrackGeometry.parsePath(<String, Object?>{
        'points': <Map<String, Object?>>[
          <String, Object?>{'lat': 49.1840, 'lng': -123.1450},
          <String, Object?>{'lat': 49.1842, 'lng': -123.1445},
          <String, Object?>{'lat': 49.1838, 'lng': -123.1442},
        ],
      });

      expect(path!.closed, isTrue);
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

  group('TrackGeometry encoders — round trip', () {
    test('encodeSegment(parseSegment(x)) reproduces the seed fixture', () {
      final GeoSegment segment = TrackGeometry.parseSegment(startLineJson)!;

      expect(TrackGeometry.encodeSegment(segment), startLineJson);
    });

    test('parseSegment(encodeSegment(x)) == x', () {
      const GeoSegment segment = GeoSegment(
        a: GeoPoint(latitude: 1.5, longitude: -2.5),
        b: GeoPoint(latitude: 3.5, longitude: -4.5),
      );

      final GeoSegment? reparsed = TrackGeometry.parseSegment(
        TrackGeometry.encodeSegment(segment),
      );

      expect(reparsed, isNotNull);
      expect(reparsed!.a, segment.a);
      expect(reparsed.b, segment.b);
    });

    test('encodeSegments(parseSegments(x)) reproduces the seed fixture', () {
      final List<GeoSegment> segments = TrackGeometry.parseSegments(
        splitLinesJson,
      );

      expect(TrackGeometry.encodeSegments(segments), splitLinesJson);
    });

    test('parseSegments(encodeSegments(x)) == x', () {
      final List<GeoSegment> segments = <GeoSegment>[
        const GeoSegment(
          a: GeoPoint(latitude: 1, longitude: 2),
          b: GeoPoint(latitude: 3, longitude: 4),
        ),
        const GeoSegment(
          a: GeoPoint(latitude: 5, longitude: 6),
          b: GeoPoint(latitude: 7, longitude: 8),
        ),
      ];

      final List<GeoSegment> reparsed = TrackGeometry.parseSegments(
        TrackGeometry.encodeSegments(segments),
      );

      expect(reparsed, hasLength(2));
      expect(reparsed[0].a, segments[0].a);
      expect(reparsed[1].b, segments[1].b);
    });

    test('encodePoints(parsePoints(x)) reproduces the seed fixture', () {
      final List<GeoPoint> corners = TrackGeometry.parsePoints(cornersJson);

      expect(TrackGeometry.encodePoints(corners), cornersJson);
    });

    test('parsePoints(encodePoints(x)) == x', () {
      final List<GeoPoint> points = <GeoPoint>[
        const GeoPoint(latitude: 10, longitude: 20),
        const GeoPoint(latitude: 30, longitude: 40),
      ];

      final List<GeoPoint> reparsed = TrackGeometry.parsePoints(
        TrackGeometry.encodePoints(points),
      );

      expect(reparsed, points);
    });

    test('encodePath(parsePath(x)) reproduces the seed fixture apart from '
        'inDir, which is dropped deliberately', () {
      final TrackPath path = TrackGeometry.parsePath(sampleDrivingLineJson)!;

      final Map<String, Object?> encoded = TrackGeometry.encodePath(path);

      expect(encoded.containsKey('inDir'), isFalse);
      expect(encoded['closed'], sampleDrivingLineJson['closed']);
      expect(
        encoded['points'],
        sampleDrivingLineJson['points']! as List<Object?>,
      );
    });

    test('parsePath(encodePath(x)) == x, including handles', () {
      const TrackPath path = TrackPath(
        points: <TrackPathPoint>[
          TrackPathPoint(
            point: GeoPoint(latitude: 1, longitude: 2),
            incoming: GeoPoint(latitude: 0.9, longitude: 1.9),
            outgoing: GeoPoint(latitude: 1.1, longitude: 2.1),
          ),
          // A point with no handles — the encoder must omit prev/next rather
          // than write them as null, matching what the parser expects.
          TrackPathPoint(point: GeoPoint(latitude: 3, longitude: 4)),
        ],
        closed: false,
      );

      final TrackPath? reparsed = TrackGeometry.parsePath(
        TrackGeometry.encodePath(path),
      );

      expect(reparsed, isNotNull);
      expect(reparsed!.closed, isFalse);
      expect(reparsed.points, hasLength(2));
      expect(reparsed.points[0].point, path.points[0].point);
      expect(reparsed.points[0].incoming, path.points[0].incoming);
      expect(reparsed.points[0].outgoing, path.points[0].outgoing);
      expect(reparsed.points[1].incoming, isNull);
      expect(reparsed.points[1].outgoing, isNull);
    });

    test('a point without handles encodes with no prev/next keys', () {
      const TrackPath path = TrackPath(
        points: <TrackPathPoint>[
          TrackPathPoint(point: GeoPoint(latitude: 1, longitude: 2)),
          TrackPathPoint(point: GeoPoint(latitude: 3, longitude: 4)),
        ],
        closed: true,
      );

      final Map<String, Object?> encoded = TrackGeometry.encodePath(path);
      final List<Object?> points = encoded['points']! as List<Object?>;

      for (final Object? point in points) {
        final Map<String, Object?> pointMap = point! as Map<String, Object?>;
        expect(pointMap.containsKey('prev'), isFalse);
        expect(pointMap.containsKey('next'), isFalse);
      }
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

  group('TrackOutline.startLineTravel', () {
    // A square lap at the equator, driven anticlockwise on the map: east along
    // the bottom edge first.
    const List<List<double>> square = <List<double>>[
      <double>[0.0, 0.0],
      <double>[0.0, 1.0],
      <double>[1.0, 1.0],
      <double>[1.0, 0.0],
    ];

    Map<String, Object?> drivingLine(List<List<double>> points) {
      return <String, Object?>{
        'points': <Map<String, Object?>>[
          for (final List<double> p in points)
            <String, Object?>{'lat': p[0], 'lng': p[1]},
        ],
        'closed': true,
      };
    }

    // Across the bottom edge, halfway along it.
    const List<double> acrossTheBottom = <double>[-0.1, 0.5, 0.1, 0.5];

    test('is the driving-line chord through the line, in driven order', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(drivingLine: drivingLine(square), startLine: acrossTheBottom),
      )!;

      expect(outline.startLineTravel, isNotNull);
      expect(
        outline.startLineTravel!.a,
        const GeoPoint(latitude: 0, longitude: 0),
      );
      expect(
        outline.startLineTravel!.b,
        const GeoPoint(latitude: 0, longitude: 1),
      );
    });

    test('reverses when the lap is driven the other way round', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(
          drivingLine: drivingLine(square.reversed.toList()),
          startLine: acrossTheBottom,
        ),
      )!;

      // Same edge, driven west: the chord now ends where it began.
      expect(
        outline.startLineTravel!.a,
        const GeoPoint(latitude: 0, longitude: 1),
      );
      expect(
        outline.startLineTravel!.b,
        const GeoPoint(latitude: 0, longitude: 0),
      );
    });

    test('does not care which end of the start line was placed first', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(
          drivingLine: drivingLine(square),
          // The same line, both posts swapped.
          startLine: <double>[0.1, 0.5, -0.1, 0.5],
        ),
      )!;

      expect(
        outline.startLineTravel!.a,
        const GeoPoint(latitude: 0, longitude: 0),
      );
      expect(
        outline.startLineTravel!.b,
        const GeoPoint(latitude: 0, longitude: 1),
      );
    });

    test('falls back to the nearest chord when a decimated lap misses', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(
          drivingLine: drivingLine(square),
          // Wholly north of the bottom edge, so nothing crosses it.
          startLine: <double>[0.02, 0.5, 0.04, 0.5],
        ),
      )!;

      expect(
        outline.startLineTravel!.a,
        const GeoPoint(latitude: 0, longitude: 0),
      );
      expect(
        outline.startLineTravel!.b,
        const GeoPoint(latitude: 0, longitude: 1),
      );
    });

    test('is null for a corner outline — apex order is not a lap', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(corners: cornersJson, startLine: startLineJson),
      )!;

      expect(outline.source, TrackLayoutSource.corners);
      expect(outline.startLineTravel, isNull);
    });

    test('is null when the layout has no start line', () {
      final TrackOutline outline = TrackOutline.resolve(
        _config(drivingLine: sampleDrivingLineJson),
      )!;

      expect(outline.startLineTravel, isNull);
    });
  });
}

double _span(List<Offset> points, double Function(Offset) axis) {
  final Iterable<double> values = points.map(axis);
  return values.reduce((double a, double b) => a > b ? a : b) -
      values.reduce((double a, double b) => a < b ? a : b);
}
