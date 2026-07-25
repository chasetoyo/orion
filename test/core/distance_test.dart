import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/measurements.dart';

void main() {
  group('Distance', () {
    test('converts between units', () {
      const Distance mile = Distance.fromMiles(1);

      expect(mile.metres, closeTo(1609.344, 0.001));
      expect(mile.feet, closeTo(5280, 0.01));
      expect(mile.kilometres, closeTo(1.609344, 0.000001));
    });

    test('round-trips through miles', () {
      for (int m = 1; m <= 500; m += 37) {
        expect(Distance.fromMiles(m.toDouble()).miles, closeTo(m, 0.0001));
      }
    });

    test('round-trips through kilometres', () {
      for (int km = 1; km <= 500; km += 37) {
        expect(
          Distance.fromKilometres(km.toDouble()).kilometres,
          closeTo(km, 0.0001),
        );
      }
    });

    test('orders by magnitude', () {
      final List<Distance> distances = <Distance>[
        const Distance.fromMetres(500),
        const Distance.fromMetres(10),
        const Distance.fromMetres(100),
      ]..sort();

      expect(distances.map((Distance d) => d.wholeMetres), <int>[10, 100, 500]);
    });

    test('treats a centimetre of difference as the same distance', () {
      expect(
        const Distance.fromMetres(1000),
        const Distance.fromKilometres(1),
      );
    });
  });

  group('haversineBetween', () {
    test('is zero for the same point', () {
      const GeoPoint point = GeoPoint(latitude: 39.23, longitude: -77.96);

      expect(haversineBetween(point, point).metres, closeTo(0, 0.001));
    });

    test('matches a known city pair', () {
      // London to Paris is about 344 km.
      const GeoPoint london = GeoPoint(latitude: 51.5074, longitude: -0.1278);
      const GeoPoint paris = GeoPoint(latitude: 48.8566, longitude: 2.3522);

      expect(
        haversineBetween(london, paris).kilometres,
        closeTo(344, 3),
      );
    });

    test('matches a second known pair across a wide longitude span', () {
      // New York to Los Angeles is about 3936 km.
      const GeoPoint newYork = GeoPoint(latitude: 40.7128, longitude: -74.0060);
      const GeoPoint losAngeles = GeoPoint(
        latitude: 34.0522,
        longitude: -118.2437,
      );

      expect(
        haversineBetween(newYork, losAngeles).kilometres,
        closeTo(3936, 20),
      );
    });

    test('is symmetric', () {
      const GeoPoint a = GeoPoint(latitude: 39.23, longitude: -77.96);
      const GeoPoint b = GeoPoint(latitude: 33.53, longitude: -86.61);

      expect(
        haversineBetween(a, b).metres,
        closeTo(haversineBetween(b, a).metres, 0.001),
      );
    });

    test('handles antipodal points without producing NaN', () {
      // The clamp inside the formula exists for exactly this case.
      const GeoPoint north = GeoPoint(latitude: 90, longitude: 0);
      const GeoPoint south = GeoPoint(latitude: -90, longitude: 0);

      final Distance distance = haversineBetween(north, south);
      expect(distance.metres.isNaN, isFalse);
      expect(distance.kilometres, closeTo(20015, 10));
    });
  });
}
