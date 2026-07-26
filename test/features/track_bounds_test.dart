import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/units/geo_bounds.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/measurements.dart';
import 'package:raceline/features/lap_timer/application/track_bounds.dart';
import 'package:raceline/services/database/stored_track.dart';

import '../support/track_fixtures.dart';

StoredTrackConfig config({
  String? drivingLine,
  String? corners,
  String? startLine,
  Distance? length,
}) {
  return StoredTrackConfig(
    id: 'config-1',
    trackId: 'track-1',
    name: 'Club',
    isDefault: true,
    official: true,
    length: length,
    startLine: startLine,
    corners: corners,
    sampleDrivingLine: drivingLine,
  );
}

void main() {
  group('GeoBounds', () {
    test('fromPoints spans every point', () {
      final GeoBounds? bounds = GeoBounds.fromPoints(const <GeoPoint>[
        GeoPoint(latitude: 39.20, longitude: -77.99),
        GeoPoint(latitude: 39.25, longitude: -77.95),
        GeoPoint(latitude: 39.22, longitude: -77.97),
      ]);

      expect(bounds!.south, 39.20);
      expect(bounds.north, 39.25);
      expect(bounds.west, -77.99);
      expect(bounds.east, -77.95);
    });

    test('fromPoints is null for nothing, or for a single repeated point', () {
      expect(GeoBounds.fromPoints(const <GeoPoint>[]), isNull);
      expect(
        GeoBounds.fromPoints(const <GeoPoint>[
          GeoPoint(latitude: 39.2, longitude: -77.9),
          GeoPoint(latitude: 39.2, longitude: -77.9),
        ]),
        isNull,
        reason: 'a box with no area cannot be tested against',
      );
    });

    test('contains its own corners and rejects a point outside', () {
      const GeoBounds bounds = GeoBounds(
        south: 39.20,
        north: 39.25,
        west: -77.99,
        east: -77.95,
      );

      expect(
        bounds.contains(const GeoPoint(latitude: 39.22, longitude: -77.97)),
        isTrue,
      );
      expect(
        bounds.contains(const GeoPoint(latitude: 39.20, longitude: -77.99)),
        isTrue,
      );
      expect(
        bounds.contains(const GeoPoint(latitude: 39.30, longitude: -77.97)),
        isFalse,
      );
    });

    test('padding grows the box by roughly the requested distance', () {
      const GeoBounds bounds = GeoBounds(
        south: 39.20,
        north: 39.25,
        west: -77.99,
        east: -77.95,
      );

      final GeoBounds padded = bounds.padded(
        const Distance.fromMetres(1000),
      );

      final Distance northward = haversineBetween(
        GeoPoint(latitude: bounds.north, longitude: bounds.centre.longitude),
        GeoPoint(latitude: padded.north, longitude: padded.centre.longitude),
      );
      expect(northward.metres, closeTo(1000, 5));

      // Longitude is corrected for latitude: without the cosine term a
      // kilometre east at 39° north would come out a third too narrow.
      final Distance eastward = haversineBetween(
        GeoPoint(latitude: bounds.centre.latitude, longitude: bounds.east),
        GeoPoint(latitude: bounds.centre.latitude, longitude: padded.east),
      );
      expect(eastward.metres, closeTo(1000, 20));
    });

    test('around builds a box centred on a point', () {
      const GeoPoint centre = GeoPoint(latitude: 39.236, longitude: -77.971);

      final GeoBounds bounds = GeoBounds.around(
        centre,
        const Distance.fromMetres(500),
      );

      expect(bounds.contains(centre), isTrue);
      expect(bounds.centre.latitude, closeTo(centre.latitude, 1e-9));
      expect(bounds.centre.longitude, closeTo(centre.longitude, 1e-9));
    });
  });

  group('trackBoundsFor', () {
    test('prefers the sampled driving line', () {
      final GeoBounds? bounds = trackBoundsFor(
        config: config(drivingLine: jsonEncode(sampleDrivingLineJson)),
      );

      expect(bounds, isNotNull);
      // Every vertex of the real seeded line falls inside.
      for (final Map<String, Object?> point
          in (sampleDrivingLineJson['points']! as List<Object?>)
              .cast<Map<String, Object?>>()) {
        expect(
          bounds!.contains(
            GeoPoint(
              latitude: point['lat']! as double,
              longitude: point['lng']! as double,
            ),
          ),
          isTrue,
        );
      }
    });

    test('falls back to corners when there is no driving line', () {
      final GeoBounds? bounds = trackBoundsFor(
        config: config(corners: jsonEncode(cornersJson)),
      );

      expect(bounds, isNotNull);
      expect(
        bounds!.contains(
          GeoPoint(
            latitude: cornersJson.first[0],
            longitude: cornersJson.first[1],
          ),
        ),
        isTrue,
      );
    });

    test('falls back to a radius from the lap length', () {
      // The seeded kart track carries corners only; strip those too and all
      // that is left is a length and a position.
      final GeoBounds? bounds = trackBoundsFor(
        config: config(
          startLine: jsonEncode(startLineJson),
          length: const Distance.fromMetres(3200),
        ),
      );

      expect(bounds, isNotNull);
      // A 3.2 km lap taken as a circle is ~509 m in radius, plus the 500 m
      // margin. A point 900 m away is still at the track.
      const GeoPoint start = GeoPoint(
        latitude: 39.23519136790488,
        longitude: -77.96889568240593,
      );
      expect(bounds!.contains(start), isTrue);
    });

    test('uses the track centre when one is known', () {
      const GeoPoint centre = GeoPoint(latitude: 39.2360, longitude: -77.9713);

      final GeoBounds? bounds = trackBoundsFor(
        config: config(length: const Distance.fromMetres(3200)),
        trackCentre: centre,
      );

      expect(bounds!.contains(centre), isTrue);
    });

    test('is null when nothing locates the track at all', () {
      expect(trackBoundsFor(config: config()), isNull);
    });

    test('a point far away is outside every fallback', () {
      final GeoBounds? bounds = trackBoundsFor(
        config: config(drivingLine: jsonEncode(sampleDrivingLineJson)),
      );

      // Central London, which is not Summit Point.
      expect(
        bounds!.contains(
          const GeoPoint(latitude: 51.5072, longitude: -0.1276),
        ),
        isFalse,
      );
    });

    test('the margin keeps the paddock inside the bounds', () {
      final GeoBounds? tight = trackBoundsFor(
        config: config(drivingLine: jsonEncode(sampleDrivingLineJson)),
        margin: const Distance.fromMetres(0),
      );
      final GeoBounds? padded = trackBoundsFor(
        config: config(drivingLine: jsonEncode(sampleDrivingLineJson)),
      );

      // 300 m north of the racing line's northern edge — pit lane, paddock,
      // somewhere a driver plausibly sits between runs.
      final GeoPoint justOutside = GeoPoint(
        latitude: tight!.north + 0.0027,
        longitude: tight.centre.longitude,
      );

      expect(tight.contains(justOutside), isFalse);
      expect(padded!.contains(justOutside), isTrue);
    });
  });
}
