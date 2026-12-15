import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/driving_line_backfill.dart';
import 'package:orion/services/api/models/track_geometry.dart';

/// A circuit-sized loop, sampled the way a lap is: far more fixes than the
/// shape needs, most of them saying nothing new.
List<GeoPoint> _lap({int samples = 2000, double radiusMetres = 400}) {
  const GeoPoint centre = GeoPoint(latitude: 39.2350, longitude: -77.9720);
  final double perDegreeLat = radiusMetres / 111320;
  final double perDegreeLng =
      radiusMetres / (111320 * math.cos(centre.latitude * math.pi / 180));

  return <GeoPoint>[
    for (int i = 0; i < samples; i++)
      () {
        final double t = 2 * math.pi * i / samples;
        return GeoPoint(
          latitude: centre.latitude + math.sin(t) * perDegreeLat,
          // Squashed on one axis so the loop is an oval rather than a circle,
          // which is what makes an over-eager tolerance visible.
          longitude: centre.longitude + math.cos(t) * perDegreeLng * 0.6,
        );
      }(),
  ];
}

void main() {
  group('simplify', () {
    test('a lap comes down to a shape the renderer can draw', () {
      final List<GeoPoint> kept = DrivingLineBackfill.simplify(_lap());

      expect(kept.length, lessThanOrEqualTo(DrivingLineBackfill.maxPoints));
      expect(kept.length, greaterThan(3));
      // Both ends survive: RDP keeps them by construction, and a lap that lost
      // its last fix would not close.
      expect(kept.first, _lap().first);
      expect(kept.last, _lap().last);
    });

    test('a short lap is left alone', () {
      // Under the floor there is nothing to gain by throwing fixes away, and
      // a scribble is what is left if you do.
      final List<GeoPoint> short = _lap(samples: 12);
      expect(DrivingLineBackfill.simplify(short), short);
    });

    test('the order the track was driven in is preserved', () {
      final List<GeoPoint> kept = DrivingLineBackfill.simplify(_lap());
      final List<GeoPoint> lap = _lap();

      int previous = -1;
      for (final GeoPoint point in kept) {
        final int at = lap.indexOf(point);
        expect(at, greaterThan(previous));
        previous = at;
      }
    });
  });

  group('pathFrom', () {
    test('a circuit closes and every vertex is curved', () {
      final TrackPath? path = DrivingLineBackfill.pathFrom(
        _lap(),
        closed: true,
      );

      expect(path, isNotNull);
      expect(path!.closed, isTrue);
      // Closed, so even the first and last vertices have neighbours on both
      // sides and get handles.
      for (final TrackPathPoint point in path.points) {
        expect(point.incoming, isNotNull);
        expect(point.outgoing, isNotNull);
      }
    });

    test('an open stage leaves its ends straight', () {
      // Inventing a curve past the last fix would draw a road nobody drove.
      final TrackPath? path = DrivingLineBackfill.pathFrom(
        _lap(),
        closed: false,
      );

      expect(path, isNotNull);
      expect(path!.closed, isFalse);
      expect(path.points.first.incoming, isNull);
      expect(path.points.first.outgoing, isNull);
      expect(path.points.last.incoming, isNull);
      expect(path.points.last.outgoing, isNull);
      expect(path.points[1].outgoing, isNotNull);
    });

    test('a handle sits between its neighbours, not on top of its vertex', () {
      final TrackPath path = DrivingLineBackfill.pathFrom(
        _lap(),
        closed: true,
      )!;
      final TrackPathPoint point = path.points[2];

      expect(point.incoming, isNot(point.point));
      expect(point.outgoing, isNot(point.point));
    });

    test('too little to describe anything produces nothing', () {
      expect(
        DrivingLineBackfill.pathFrom(const <GeoPoint>[], closed: true),
        isNull,
      );
      expect(
        DrivingLineBackfill.pathFrom(<GeoPoint>[_lap().first], closed: true),
        isNull,
      );
    });

    test('the result survives a round trip through the wire format', () {
      // The geometry columns are a client-side contract: nothing on the server
      // inspects them, so what we write has to be what we can read back.
      final TrackPath path = DrivingLineBackfill.pathFrom(
        _lap(),
        closed: true,
      )!;
      final TrackPath? parsed = TrackGeometry.parsePath(
        TrackGeometry.encodePath(path),
      );

      expect(parsed, isNotNull);
      expect(parsed!.closed, isTrue);
      expect(parsed.points, hasLength(path.points.length));
      expect(parsed.points.first.point, path.points.first.point);
      expect(parsed.points.first.outgoing, path.points.first.outgoing);
    });
  });
}
