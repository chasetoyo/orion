import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/tracks/application/driving_line_backfill_controller.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const String _configId = 'config-mine';
const String _trackId = 'track-mine';

/// A layout this driver placed themselves: timing lines, and no shape yet.
StoredTrackConfig _config({String? drivingLine, String? createdBy = 'me'}) {
  return StoredTrackConfig(
    id: _configId,
    trackId: _trackId,
    name: 'Main',
    isDefault: true,
    official: false,
    createdBy: createdBy,
    startLine: '[39.235,-77.971,39.2352,-77.9715]',
    sampleDrivingLine: drivingLine,
  );
}

ProviderContainer _container(
  ScriptedHttpService http, {
  StoredTrackConfig? config,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(http),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[
          storedTrack(
            id: _trackId,
            name: 'Airfield Sprint',
            userId: 'me',
            configs: <StoredTrackConfig>[config ?? _config()],
          ),
        ]),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

RecordedSession _recording({String? configId = _configId}) {
  return RecordedSession(
    id: 'rec-1',
    trackConfigId: configId,
    sessionType: SessionType.circuit,
    startedAt: DateTime.utc(2026, 8, 30),
    endedAt: DateTime.utc(2026, 8, 30, 0, 20),
    uploadState: RecordingUploadState.uploaded,
    createdAt: DateTime.utc(2026, 8, 30),
    lapCount: 2,
  );
}

/// An out-lap and then two racing laps, each a loop 0.01° further north than
/// the last so a test can tell which one was drawn.
List<RecordedSample> _samples() {
  const int perLap = 400;
  const double radius = 0.004;

  return <RecordedSample>[
    for (int lap = 0; lap < 3; lap++)
      for (int i = 0; i < perLap; i++)
        () {
          final double t = 2 * math.pi * i / perLap;
          return RecordedSample(
            lapNumber: lap,
            elapsedS: (lap * perLap + i).toDouble(),
            lat: 39.235 + lap * 0.01 + math.sin(t) * radius,
            lng: -77.971 + math.cos(t) * radius * 0.6,
            recordedAt: DateTime.utc(2026, 8, 30),
          );
        }(),
  ];
}

Object? _body(ScriptedHttpService http, int index) => http.writes[index].body;

void main() {
  test('a driven lap gives an undrawn layout its shape', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      <String, Object?>{'id': _configId, 'track_id': _trackId, 'name': 'Main'},
      <String, Object?>{'tracks': <Object?>[]},
    ]);
    final ProviderContainer container = _container(http);

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(recording: _recording(), samples: _samples());

    expect(drawn, isTrue);
    expect(http.paths.first, '/api/v1/tracks/$_trackId/configs/$_configId');

    final Map<String, Object?> body = _body(http, 0)! as Map<String, Object?>;
    // Only the driving line: the layout's own geometry is not being edited,
    // and an update that resent it could clobber a change made elsewhere.
    expect(body.keys, <String>['sample_driving_line']);

    final Map<String, Object?> path =
        body['sample_driving_line']! as Map<String, Object?>;
    expect(path['closed'], isTrue);
    expect((path['points']! as List<Object?>).length, greaterThan(3));
  });

  test('the first completed lap is used, not the out-lap', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      <String, Object?>{'id': _configId, 'track_id': _trackId, 'name': 'Main'},
      <String, Object?>{'tracks': <Object?>[]},
    ]);
    final ProviderContainer container = _container(http);

    await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(recording: _recording(), samples: _samples());

    final Map<String, Object?> body = _body(http, 0)! as Map<String, Object?>;
    final Map<String, Object?> path =
        body['sample_driving_line']! as Map<String, Object?>;
    final Map<String, Object?> first =
        (path['points']! as List<Object?>).first! as Map<String, Object?>;

    // Lap 1's loop is centred 0.01° north of the out-lap's. Drawing the drive
    // out of the pits would put the track in the wrong place entirely.
    expect(first['lat'], closeTo(39.245, 0.005));
  });

  test('a layout that already has a line is left alone', () async {
    // First lap wins. Redrawing a track under a driver who has learned to
    // recognise its shape is worse than the tidier curve is worth.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = _container(
      http,
      config: _config(drivingLine: '{"points":[],"closed":true}'),
    );

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(recording: _recording(), samples: _samples());

    expect(drawn, isFalse);
    expect(http.paths, isEmpty);
  });

  test('a layout this driver does not own is not touched', () async {
    // The server refuses it, and a request that always fails is worse than
    // not making it. Seeded circuits get their geometry server-side.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = _container(
      http,
      config: _config(createdBy: null),
    );

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(recording: _recording(), samples: _samples());

    expect(drawn, isFalse);
    expect(http.paths, isEmpty);
  });

  test('a free drive has no layout to draw on', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = _container(http);

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(
          recording: _recording(configId: null),
          samples: _samples(),
        );

    expect(drawn, isFalse);
    expect(http.paths, isEmpty);
  });

  test('a drive that never completed a lap draws nothing', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[]);
    final ProviderContainer container = _container(http);

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(
          recording: _recording(),
          samples: <RecordedSample>[
            for (int i = 0; i < 50; i++)
              RecordedSample(
                lapNumber: 0,
                elapsedS: i.toDouble(),
                lat: 39.235 + i * 0.00002,
                lng: -77.971,
                recordedAt: DateTime.utc(2026, 8, 30),
              ),
          ],
        );

    expect(drawn, isFalse);
    expect(http.paths, isEmpty);
  });

  test('a refused update is silent, so the next lap can try again', () async {
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      const ServerFailure(statusCode: 403),
    ]);
    final ProviderContainer container = _container(http);

    final bool drawn = await container
        .read(drivingLineBackfillControllerProvider.notifier)
        .backfillFor(recording: _recording(), samples: _samples());

    expect(drawn, isFalse);
  });
}
