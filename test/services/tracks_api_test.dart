import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/services/api/api_timeouts.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/api/models/track_requests.dart';
import 'package:orion/services/api/tracks_api.dart';

import '../support/scripted_http_service.dart';
import '../support/track_fixtures.dart';

Map<String, Object?> _trackJson({String id = 'track-1', String? userId}) {
  return <String, Object?>{
    'id': id,
    'name': 'Private Circuit',
    'official': false,
    'user_id': ?userId,
  };
}

Map<String, Object?> _configJson({
  String id = 'config-1',
  String trackId = 'track-1',
}) {
  return <String, Object?>{
    'id': id,
    'track_id': trackId,
    'name': 'Default',
    'is_default': false,
    'official': false,
  };
}

void main() {
  group('TracksApi.listTracks', () {
    test('asks for the bulk timeout, not the five-second default', () async {
      // A first sync walks the whole catalog, a hundred tracks at a time with
      // every configuration embedded. Five seconds is the right ceiling for
      // the small calls around it, and the wrong one for this.
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'tracks': <Object?>[
            <String, Object?>{'track': _trackJson(), 'configs': <Object?>[]},
          ],
        },
      ]);

      await TracksApi(http).listTracks();

      expect(http.timeouts.single, ApiTimeouts.bulk);
    });
  });

  group('TracksApi.trackIds', () {
    Future<Result<Set<String>>> ask(Map<String, Object?> body) =>
        TracksApi(ScriptedHttpService(<Object?>[body])).trackIds();

    test('reads a complete list', () async {
      final Result<Set<String>> result = await ask(<String, Object?>{
        'ids': <Object?>['a', 'b'],
        'count': 2,
      });

      expect((result as Ok<Set<String>>).value, <String>{'a', 'b'});
    });

    test('refuses a list that is empty, short or not counted', () async {
      // Tracks are deleted for not being in it. The transport turns the throw
      // into an Err.
      for (final Map<String, Object?> body in <Map<String, Object?>>[
        <String, Object?>{},
        <String, Object?>{'ids': <Object?>[], 'count': 0},
        <String, Object?>{
          'ids': <Object?>['a'],
          'count': 2,
        },
        <String, Object?>{
          'ids': <Object?>['a'],
        },
        <String, Object?>{
          'ids': <Object?>['a', 7],
          'count': 2,
        },
      ]) {
        await expectLater(() => ask(body), throwsFormatException);
      }
    });
  });

  group('TracksApi.createTrack', () {
    test('POSTs to /tracks and decodes the bare track', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(userId: 'user-1'),
      ]);
      final TracksApi api = TracksApi(http);

      final Result<ApiTrack> result = await api.createTrack(
        const CreateTrackRequest(name: 'Private Circuit'),
      );

      expect(result, isA<Ok<ApiTrack>>());
      expect((result as Ok<ApiTrack>).value.userId, 'user-1');
      expect(http.writes.single.method, 'POST');
      expect(http.paths.single, '/api/v1/tracks');
    });

    test('a create request carries only the fields that were set', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(),
      ]);
      final TracksApi api = TracksApi(http);

      await api.createTrack(const CreateTrackRequest(name: 'Private Circuit'));

      expect(http.writes.single.body, <String, Object?>{
        'name': 'Private Circuit',
      });
    });
  });

  group('TracksApi.updateTrack', () {
    test('PUTs to /tracks/{id} and decodes the bare track', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(id: 'track-9'),
      ]);
      final TracksApi api = TracksApi(http);

      final Result<ApiTrack> result = await api.updateTrack(
        'track-9',
        const UpdateTrackRequest(name: 'Renamed'),
      );

      expect((result as Ok<ApiTrack>).value.id, 'track-9');
      expect(http.writes.single.method, 'PUT');
      expect(http.paths.single, '/api/v1/tracks/track-9');
    });

    test(
      'an update with one field set serialises to exactly one key',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _trackJson(),
        ]);
        final TracksApi api = TracksApi(http);

        await api.updateTrack(
          'track-1',
          const UpdateTrackRequest(name: 'Renamed'),
        );

        expect(http.writes.single.body, <String, Object?>{'name': 'Renamed'});
      },
    );

    test('bounds and center encode as nested objects', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(),
      ]);
      final TracksApi api = TracksApi(http);

      await api.updateTrack(
        'track-1',
        const UpdateTrackRequest(
          bounds: TrackBounds(north: 1, east: 2, south: -1, west: -2),
          center: GeoPoint(latitude: 0.5, longitude: 0.25),
        ),
      );

      expect(http.writes.single.body, <String, Object?>{
        'bounds': <String, Object?>{
          'north': 1.0,
          'east': 2.0,
          'south': -1.0,
          'west': -2.0,
        },
        'center': <String, Object?>{'lat': 0.5, 'lng': 0.25},
      });
    });
  });

  group('TracksApi.deleteTrack', () {
    test('DELETEs /tracks/{id} and ignores the empty 204 body', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
      final TracksApi api = TracksApi(http);

      final Result<void> result = await api.deleteTrack('track-1');

      expect(result, isA<Ok<void>>());
      expect(http.writes.single.method, 'DELETE');
      expect(http.paths.single, '/api/v1/tracks/track-1');
    });
  });

  group('TracksApi.createTrackConfig', () {
    test('POSTs to /tracks/{id}/configs and decodes the bare config', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _configJson(),
      ]);
      final TracksApi api = TracksApi(http);

      final Result<ApiTrackConfig> result = await api.createTrackConfig(
        'track-1',
        const CreateTrackConfigRequest(name: 'Default'),
      );

      expect((result as Ok<ApiTrackConfig>).value.trackId, 'track-1');
      expect(http.writes.single.method, 'POST');
      expect(http.paths.single, '/api/v1/tracks/track-1/configs');
    });

    test('geometry fields encode into the documented shapes', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _configJson(),
      ]);
      final TracksApi api = TracksApi(http);

      final GeoSegment startLine = TrackGeometry.parseSegment(startLineJson)!;
      final List<GeoSegment> splitLines = TrackGeometry.parseSegments(
        splitLinesJson,
      );
      final List<GeoPoint> corners = TrackGeometry.parsePoints(cornersJson);
      final TrackPath drivingLine = TrackGeometry.parsePath(
        sampleDrivingLineJson,
      )!;

      await api.createTrackConfig(
        'track-1',
        CreateTrackConfigRequest(
          name: 'Default',
          startLine: startLine,
          splitLines: splitLines,
          corners: corners,
          sampleDrivingLine: drivingLine,
        ),
      );

      final Map<String, Object?> body =
          http.writes.single.body! as Map<String, Object?>;
      expect(body['start_line'], startLineJson);
      expect(body['split_lines'], splitLinesJson);
      expect(body['corners'], cornersJson);
      // inDir is dropped deliberately — see TrackGeometry.encodePath.
      expect(
        (body['sample_driving_line']! as Map<String, Object?>).containsKey(
          'inDir',
        ),
        isFalse,
      );
      expect(body.containsKey('finish_line'), isFalse);
    });
  });

  group('TracksApi.updateTrackConfig', () {
    test('PUTs to /tracks/{id}/configs/{configId}', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _configJson(id: 'config-9'),
      ]);
      final TracksApi api = TracksApi(http);

      final Result<ApiTrackConfig> result = await api.updateTrackConfig(
        'track-1',
        'config-9',
        const UpdateTrackConfigRequest(isDefault: true),
      );

      expect((result as Ok<ApiTrackConfig>).value.id, 'config-9');
      expect(http.writes.single.method, 'PUT');
      expect(http.paths.single, '/api/v1/tracks/track-1/configs/config-9');
    });

    test(
      'an update with one field set serialises to exactly one key',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _configJson(),
        ]);
        final TracksApi api = TracksApi(http);

        await api.updateTrackConfig(
          'track-1',
          'config-1',
          const UpdateTrackConfigRequest(isDefault: true),
        );

        expect(http.writes.single.body, <String, Object?>{'is_default': true});
      },
    );

    test(
      'deleted is settable through the update, unlike the DELETE route',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _configJson(),
        ]);
        final TracksApi api = TracksApi(http);

        await api.updateTrackConfig(
          'track-1',
          'config-1',
          const UpdateTrackConfigRequest(deleted: true),
        );

        expect(http.writes.single.body, <String, Object?>{'deleted': true});
      },
    );
  });

  group('TracksApi.deleteTrackConfig', () {
    test('DELETEs /tracks/{id}/configs/{configId}', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[null]);
      final TracksApi api = TracksApi(http);

      final Result<void> result = await api.deleteTrackConfig(
        'track-1',
        'config-1',
      );

      expect(result, isA<Ok<void>>());
      expect(http.writes.single.method, 'DELETE');
      expect(http.paths.single, '/api/v1/tracks/track-1/configs/config-1');
    });
  });
}
