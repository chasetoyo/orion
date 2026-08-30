import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/layout_draft.dart';
import 'package:orion/features/tracks/application/track_editor_controller.dart';
import 'package:orion/features/tracks/application/track_editor_target.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/track_fixtures.dart';

const GeoPoint _a = GeoPoint(latitude: 39.2350, longitude: -77.9720);
const GeoPoint _b = GeoPoint(latitude: 39.2351, longitude: -77.9718);
const GeoPoint _c = GeoPoint(latitude: 39.2360, longitude: -77.9700);

Map<String, Object?> _trackJson() => <String, Object?>{
  'id': 'track-new',
  'name': 'Airfield Sprint',
};

Map<String, Object?> _configJson() => <String, Object?>{
  'id': 'config-new',
  'track_id': 'track-new',
  'name': 'Main',
};

/// One page of the catalog sync every successful save finishes with.
Map<String, Object?> _emptySync() => <String, Object?>{'tracks': <Object?>[]};

/// A stored track carrying the fixture geometry, so `EditConfig` has something
/// to seed from.
StoredTrack _stored() => storedTrack(
  id: summitPointId,
  name: 'Summit Point',
  configs: <StoredTrackConfig>[
    StoredTrackConfig(
      id: 'config-1',
      trackId: summitPointId,
      name: 'Club',
      isDefault: true,
      official: true,
      startLine: jsonEncode(startLineJson),
      splitLines: jsonEncode(splitLinesJson),
      corners: jsonEncode(cornersJson),
    ),
  ],
);

ProviderContainer _container(ScriptedHttpService http) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(http),
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[_stored()]),
      ),
      // Every save finishes with a catalog sync, which reads the last-synced
      // marker out of preferences.
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

TrackEditorController _controller(
  ProviderContainer container,
  TrackEditorTarget target,
) => container.read(trackEditorControllerProvider(target).notifier);

TrackEditorState _state(
  ProviderContainer container,
  TrackEditorTarget target,
) => container.read(trackEditorControllerProvider(target));

Map<String, Object?> _body(ScriptedHttpService http, int index) =>
    http.writes[index].body! as Map<String, Object?>;

void main() {
  group('NewTrack', () {
    test('creates the track, then its first layout as the default', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(),
        _configJson(),
        _emptySync(),
      ]);
      final ProviderContainer container = _container(http);
      const TrackEditorTarget target = NewTrack();

      final TrackEditorController controller = _controller(container, target)
        ..setName('Airfield Sprint')
        ..setLayoutName('Main')
        ..placeAt(_a)
        ..placeAt(_b);

      expect(await controller.save(), 'track-new');

      expect(http.paths.take(2), <String>[
        '/api/v1/tracks',
        '/api/v1/tracks/track-new/configs',
      ]);
      // The first layout on a brand-new track is the one to time against.
      expect(_body(http, 1)['is_default'], isTrue);
      // Never claimed: `official` is the server's word for catalog data.
      expect(_body(http, 0).containsKey('official'), isFalse);
      expect(_body(http, 0).containsKey('length_m'), isFalse);
    });

    test(
      'a failed layout leaves the track, and retrying only sends the layout',
      () async {
        // Recoverable in that direction and not the other: a named track with
        // no layout can be given one, where a layout with no track is nothing.
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          _trackJson(),
          const NetworkFailure(),
          _configJson(),
          _emptySync(),
        ]);
        final ProviderContainer container = _container(http);
        const TrackEditorTarget target = NewTrack();

        final TrackEditorController controller = _controller(container, target)
          ..setName('Airfield Sprint')
          ..placeAt(_a)
          ..placeAt(_b);

        expect(await controller.save(), isNull);
        expect(_state(container, target).failure, isNotNull);

        expect(await controller.save(), 'track-new');
        expect(http.paths.take(3), <String>[
          '/api/v1/tracks',
          '/api/v1/tracks/track-new/configs',
          '/api/v1/tracks/track-new/configs',
        ], reason: 'the track must not be created twice');
      },
    );

    test('will not save without a start line and a name', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = NewTrack();

      // A start line is the one thing a lap timer cannot work without: it is
      // what a lap is measured between.
      final TrackEditorController controller = _controller(container, target)
        ..setName('Airfield Sprint');
      expect(_state(container, target).canSave, isFalse);

      controller
        ..placeAt(_a)
        ..placeAt(_b);
      expect(_state(container, target).canSave, isTrue);
    });

    test('changing step drops a half-placed line', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = NewTrack();

      _controller(container, target)
        ..setStep(TrackEditorStep.sectors)
        ..placeAt(_a)
        ..setStep(TrackEditorStep.start)
        ..placeAt(_b);

      final LayoutDraft draft = _state(container, target).draft;
      // The first tap's post did not survive the step change and so did not
      // pair with the second, which is waiting for a partner of its own.
      expect(draft.pendingPost, _b);
      expect(draft.splitLines, isEmpty);
    });

    test('step 2 places nothing until a finish line is asked for', () {
      // Its resting state is a question. A tap before it is answered would
      // draw a finish line onto a circuit that finishes where it starts.
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = NewTrack();

      final TrackEditorController controller = _controller(container, target)
        ..setStep(TrackEditorStep.finish)
        ..tapAt(_a, toleranceMetres: 25);
      expect(_state(container, target).draft.pendingPost, isNull);

      controller
        ..armFinish()
        ..tapAt(_a, toleranceMetres: 25)
        ..tapAt(_b, toleranceMetres: 25);
      expect(_state(container, target).draft.finishLine, isNotNull);
    });

    test('restarting a step clears only that step', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = NewTrack();

      final TrackEditorController controller = _controller(container, target)
        ..placeAt(_a)
        ..placeAt(_b)
        ..setStep(TrackEditorStep.sectors)
        ..placeAt(_c)
        ..placeAt(_a)
        ..restartStep();

      final LayoutDraft draft = _state(container, target).draft;
      expect(draft.splitLines, isEmpty);
      expect(draft.startLine, isNotNull);

      // And it is one undo away, because a restart hit by mistake at the end
      // of a step is otherwise a lot of taps to redo.
      controller.undo();
      expect(_state(container, target).draft.splitLines, hasLength(1));
    });
  });

  group('NewConfig', () {
    test('omits is_default so the server decides', () async {
      // A private layout must not reorder a seeded circuit for everyone.
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _configJson(),
        _emptySync(),
      ]);
      final ProviderContainer container = _container(http);
      const TrackEditorTarget target = NewConfig('track-1');

      final TrackEditorController controller = _controller(container, target)
        ..setLayoutName('Club layout')
        ..placeAt(_a)
        ..placeAt(_b);

      expect(await controller.save(), 'track-1');
      expect(http.paths.first, '/api/v1/tracks/track-1/configs');
      expect(_body(http, 0).containsKey('is_default'), isFalse);
      expect(_body(http, 0)['name'], 'Club layout');
    });
  });

  group('EditConfig', () {
    test('seeds the draft from the stored layout', () async {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = EditConfig(
        trackId: summitPointId,
        configId: 'config-1',
      );

      await _controller(container, target).ready;

      final TrackEditorState state = _state(container, target);
      expect(state.layoutName, 'Club');
      expect(state.draft.startLine, isNotNull);
      expect(state.draft.splitLines, hasLength(2));
    });

    test('sends the geometry as an update', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _configJson(),
        _emptySync(),
      ]);
      final ProviderContainer container = _container(http);
      const TrackEditorTarget target = EditConfig(
        trackId: summitPointId,
        configId: 'config-1',
      );

      final TrackEditorController controller = _controller(container, target);
      await controller.ready;
      controller
        ..setStep(TrackEditorStep.sectors)
        ..placeAt(_c)
        ..placeAt(_a);

      expect(await controller.save(), summitPointId);
      expect(
        http.paths.first,
        '/api/v1/tracks/$summitPointId/configs/config-1',
      );
      expect(_body(http, 0)['start_line'], isA<List<Object?>>());
      expect(_body(http, 0).containsKey('is_default'), isFalse);
    });
  });

  group('EditTrack', () {
    test('sends the name and types, and no geometry', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(),
        _emptySync(),
      ]);
      final ProviderContainer container = _container(http);
      const TrackEditorTarget target = EditTrack('track-1');

      final TrackEditorController controller = _controller(container, target)
        ..setName('Renamed')
        ..setTypes(<TrackType>[TrackType.kart]);

      expect(await controller.save(), 'track-1');
      final Map<String, Object?> body = _body(http, 0);
      expect(body['name'], 'Renamed');
      expect(body['types'], <String>['kart']);
      expect(body.containsKey('start_line'), isFalse);
    });

    test('seeds the name and types from the catalog', () async {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      const TrackEditorTarget target = EditTrack(summitPointId);

      await _controller(container, target).ready;

      final TrackEditorState state = _state(container, target);
      expect(state.name, 'Summit Point');
      // No map step, so a start line is not required to save.
      expect(state.canSave, isTrue);
    });
  });
}
