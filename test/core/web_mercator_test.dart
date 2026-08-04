import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/web_mercator.dart';

/// Summit Point Motorsports Park, near enough.
const GeoPoint _summit = GeoPoint(latitude: 39.2360, longitude: -77.9713);

void main() {
  group('project', () {
    test('puts null island in the middle of the single zoom-0 tile', () {
      const GeoPoint origin = GeoPoint(latitude: 0, longitude: 0);
      final Offset pixel = WebMercator.project(origin, 0);

      expect(pixel.dx, closeTo(128, 1e-9));
      expect(pixel.dy, closeTo(128, 1e-9));
    });

    test('doubles its coordinates for every zoom level', () {
      final Offset atTen = WebMercator.project(_summit, 10);
      final Offset atEleven = WebMercator.project(_summit, 11);

      expect(atEleven.dx, closeTo(atTen.dx * 2, 1e-6));
      expect(atEleven.dy, closeTo(atTen.dy * 2, 1e-6));
    });

    test('grows east and south, the way tiles are numbered', () {
      final Offset west = WebMercator.project(
        const GeoPoint(latitude: 39, longitude: -78),
        12,
      );
      final Offset east = WebMercator.project(
        const GeoPoint(latitude: 39, longitude: -77),
        12,
      );
      final Offset south = WebMercator.project(
        const GeoPoint(latitude: 38, longitude: -78),
        12,
      );

      expect(east.dx, greaterThan(west.dx));
      expect(south.dy, greaterThan(west.dy));
    });

    test('clamps past the latitude the tile grid is cut at', () {
      // Beyond the cut Mercator runs off to infinity; a tile scheme has to
      // stop somewhere, and a NaN here would take the whole map with it.
      final Offset pole = WebMercator.project(
        const GeoPoint(latitude: 89.9, longitude: 0),
        4,
      );

      expect(pole.dy, closeTo(0, 1e-6));
      expect(pole.dy.isFinite, isTrue);
    });
  });

  test('unproject is the exact inverse of project', () {
    for (final GeoPoint point in <GeoPoint>[
      _summit,
      const GeoPoint(latitude: 0, longitude: 0),
      const GeoPoint(latitude: -33.0378, longitude: 151.1811), // Eastern Creek
      const GeoPoint(latitude: 64.1466, longitude: -21.9426), // Reykjavík
    ]) {
      final GeoPoint round = WebMercator.unproject(
        WebMercator.project(point, 17),
        17,
      );

      expect(round.latitude, closeTo(point.latitude, 1e-9));
      expect(round.longitude, closeTo(point.longitude, 1e-9));
    }
  });

  group('zoomToFit', () {
    const GeoBounds circuit = GeoBounds(
      south: 39.2300,
      north: 39.2420,
      west: -77.9800,
      east: -77.9620,
    );

    test('fits the bounds inside the viewport', () {
      const Size viewport = Size(360, 480);
      final double zoom = WebMercator.zoomToFit(circuit, viewport);

      final Offset northWest = WebMercator.project(
        GeoPoint(latitude: circuit.north, longitude: circuit.west),
        zoom,
      );
      final Offset southEast = WebMercator.project(
        GeoPoint(latitude: circuit.south, longitude: circuit.east),
        zoom,
      );

      expect(southEast.dx - northWest.dx, lessThanOrEqualTo(viewport.width));
      expect(southEast.dy - northWest.dy, lessThanOrEqualTo(viewport.height));
      // And genuinely fills the constraining axis rather than opening zoomed
      // out with the circuit swimming in the middle.
      expect(southEast.dx - northWest.dx, closeTo(viewport.width, 1e-6));
    });

    test('leaves the requested padding on every edge', () {
      const Size viewport = Size(360, 480);
      final double zoom = WebMercator.zoomToFit(circuit, viewport, padding: 24);

      final Offset northWest = WebMercator.project(
        GeoPoint(latitude: circuit.north, longitude: circuit.west),
        zoom,
      );
      final Offset southEast = WebMercator.project(
        GeoPoint(latitude: circuit.south, longitude: circuit.east),
        zoom,
      );

      expect(southEast.dx - northWest.dx, closeTo(viewport.width - 48, 1e-6));
    });

    test('a taller box is limited by the viewport height', () {
      const GeoBounds tall = GeoBounds(
        south: 39.20,
        north: 39.30,
        west: -77.9720,
        east: -77.9700,
      );
      final double zoom = WebMercator.zoomToFit(tall, const Size(360, 360));

      final Offset north = WebMercator.project(
        GeoPoint(latitude: tall.north, longitude: tall.west),
        zoom,
      );
      final Offset south = WebMercator.project(
        GeoPoint(latitude: tall.south, longitude: tall.east),
        zoom,
      );

      expect(south.dy - north.dy, closeTo(360, 1e-6));
    });

    test('a viewport smaller than its padding asks for the widest view', () {
      // Happens for one frame during a route transition, and a negative span
      // would come back as a NaN zoom.
      final double zoom = WebMercator.zoomToFit(
        circuit,
        const Size(20, 20),
        padding: 24,
      );

      expect(zoom, 0);
    });
  });
}
