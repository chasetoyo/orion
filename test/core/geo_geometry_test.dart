import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_geometry.dart';
import 'package:orion/core/units/geo_point.dart';

void main() {
  group('distanceToSegment', () {
    // A 222 m line along the prime meridian, 0.001° either side of the
    // equator, matching the gate the crossing detector's tests drive across.
    const GeoPoint a = GeoPoint(latitude: -0.001, longitude: 0);
    const GeoPoint b = GeoPoint(latitude: 0.001, longitude: 0);

    test('is zero on the line', () {
      expect(
        distanceToSegment(
          point: const GeoPoint(latitude: 0, longitude: 0),
          a: a,
          b: b,
        ).metres,
        closeTo(0, 0.01),
      );
    });

    test('measures perpendicular to the line', () {
      // 0.001° of longitude on the equator is about 111 m.
      expect(
        distanceToSegment(
          point: const GeoPoint(latitude: 0, longitude: -0.001),
          a: a,
          b: b,
        ).metres,
        closeTo(111, 1),
      );
    });

    test('measures to the nearest end when the car is alongside', () {
      // Level with the line's northern end and 111 m east of it: past the end
      // of the segment, so the answer is the distance to the end itself and
      // not to the infinite extension of the line.
      expect(
        distanceToSegment(
          point: const GeoPoint(latitude: 0.001, longitude: 0.001),
          a: a,
          b: b,
        ).metres,
        closeTo(111, 1),
      );

      // Diagonally beyond it: 111 m east and 111 m north of the end.
      expect(
        distanceToSegment(
          point: const GeoPoint(latitude: 0.002, longitude: 0.001),
          a: a,
          b: b,
        ).metres,
        closeTo(157, 2),
      );
    });

    test('foreshortens longitude away from the equator', () {
      // Summit Point sits at 39°N, where a degree of longitude is about 78% of
      // a degree of latitude. Measuring in raw degrees would call these two
      // gaps equal; they are not.
      const GeoPoint origin = GeoPoint(latitude: 39.235, longitude: -77.969);
      const double delta = 0.001;

      final double northward = distanceToSegment(
        point: const GeoPoint(latitude: 39.235 + delta, longitude: -77.969),
        a: origin,
        b: origin,
      ).metres;
      final double eastward = distanceToSegment(
        point: const GeoPoint(latitude: 39.235, longitude: -77.969 + delta),
        a: origin,
        b: origin,
      ).metres;

      expect(northward, closeTo(111, 1));
      expect(eastward / northward, closeTo(0.775, 0.01));
    });

    test('handles a line stored as a single repeated point', () {
      const GeoPoint degenerate = GeoPoint(latitude: 0, longitude: 0);
      expect(
        distanceToSegment(
          point: const GeoPoint(latitude: 0, longitude: 0.001),
          a: degenerate,
          b: degenerate,
        ).metres,
        closeTo(111, 1),
      );
    });
  });
}
