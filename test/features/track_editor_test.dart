import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/layout_draft.dart';
import 'package:orion/features/tracks/application/track_editor_controller.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const GeoPoint _a = GeoPoint(latitude: 39.2350, longitude: -77.9720);
const GeoPoint _b = GeoPoint(latitude: 39.2351, longitude: -77.9718);
const GeoPoint _c = GeoPoint(latitude: 39.2360, longitude: -77.9700);
const GeoPoint _d = GeoPoint(latitude: 39.2362, longitude: -77.9698);

Map<String, Object?> _trackJson() => <String, Object?>{
  'id': 'track-new',
  'name': 'Airfield Sprint',
};

Map<String, Object?> _configJson() => <String, Object?>{
  'id': 'config-new',
  'track_id': 'track-new',
  'name': 'Main',
};

ProviderContainer _container(ScriptedHttpService http) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      httpServiceProvider.overrideWithValue(http),
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      // The publish path finishes with a catalog sync, which reads the
      // last-synced marker out of preferences.
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('placing marks', () {
    test('the start line takes two taps, and the first one shows', () {
      // A two-tap gesture with no feedback after the first tap looks like the
      // tap was missed, which is how you get four posts and one line.
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      final TrackEditorController controller = container.read(
        trackEditorControllerProvider.notifier,
      )..placeAt(_a);
      final TrackDraft half = container
          .read(trackEditorControllerProvider)
          .draft;
      expect(half.pendingPost, _a);
      expect(half.startLine, isNull);

      controller.placeAt(_b);
      final TrackDraft draft = container
          .read(trackEditorControllerProvider)
          .draft;
      expect(draft.startLine, const GeoSegment(a: _a, b: _b));
      expect(draft.pendingPost, isNull);
    });

    test('a second start line replaces the first', () {
      // There is exactly one, so drawing another means the first was wrong.
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      final TrackEditorController controller =
          container.read(trackEditorControllerProvider.notifier)
            ..placeAt(_a)
            ..placeAt(_b)
            ..placeAt(_c)
            ..placeAt(_d);

      expect(
        container.read(trackEditorControllerProvider).draft.startLine,
        const GeoSegment(a: _c, b: _d),
      );
      expect(controller, isNotNull);
    });

    test('corners take one tap each and keep their order', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      container.read(trackEditorControllerProvider.notifier)
        ..setTool(TrackEditorTool.corners)
        ..placeAt(_a)
        ..placeAt(_b)
        ..placeAt(_c);

      expect(
        container.read(trackEditorControllerProvider).draft.corners,
        <GeoPoint>[_a, _b, _c],
      );
    });

    test('switching tools drops a half-placed line', () {
      // The next tap means something different now, so pairing it with the
      // previous tool's post would draw a line nobody asked for.
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      container.read(trackEditorControllerProvider.notifier)
        ..setTool(TrackEditorTool.sectors)
        ..placeAt(_a)
        ..setTool(TrackEditorTool.corners)
        ..placeAt(_b);

      final TrackDraft draft = container
          .read(trackEditorControllerProvider)
          .draft;
      expect(draft.pendingPost, isNull);
      expect(draft.splitLines, isEmpty);
      expect(draft.corners, <GeoPoint>[_b]);
    });

    test('undo is scoped to the active tool', () {
      // Undo on a screen with three kinds of mark has to be predictable —
      // "the last thing you did" would take a corner while the driver is
      // looking at the splits.
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      container.read(trackEditorControllerProvider.notifier)
        ..setTool(TrackEditorTool.corners)
        ..placeAt(_a)
        ..placeAt(_b)
        ..setTool(TrackEditorTool.sectors)
        ..placeAt(_c)
        ..placeAt(_d)
        ..undo();

      final TrackDraft draft = container
          .read(trackEditorControllerProvider)
          .draft;
      expect(draft.splitLines, isEmpty);
      expect(draft.corners, <GeoPoint>[_a, _b]);
    });

    test('undo takes back a half-placed post before a finished line', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      container.read(trackEditorControllerProvider.notifier)
        ..placeAt(_a)
        ..placeAt(_b)
        ..placeAt(_c)
        ..undo();

      final TrackDraft draft = container
          .read(trackEditorControllerProvider)
          .draft;
      expect(draft.pendingPost, isNull);
      // The finished line survives — the pending post was the newer mark.
      expect(draft.startLine, const GeoSegment(a: _a, b: _b));
    });
  });

  group('publishing', () {
    test('needs a name and a start line', () {
      final ProviderContainer container = _container(
        ScriptedHttpService(<Object?>[]),
      );
      final TrackEditorController controller = container.read(
        trackEditorControllerProvider.notifier,
      );

      expect(
        container.read(trackEditorControllerProvider).draft.canPublish,
        isFalse,
      );

      controller.setName('Airfield Sprint');
      // Named but nowhere to time from: a lap is measured between crossings of
      // the start line, so without one there is nothing to record.
      expect(
        container.read(trackEditorControllerProvider).draft.canPublish,
        isFalse,
      );

      controller
        ..placeAt(_a)
        ..placeAt(_b);
      expect(
        container.read(trackEditorControllerProvider).draft.canPublish,
        isTrue,
      );
    });

    test('sends the track, then its layout', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        _trackJson(),
        _configJson(),
        // The sync the controller runs afterwards so the new track lands in
        // the local catalog.
        <String, Object?>{'tracks': <Object?>[]},
      ]);
      final ProviderContainer container = _container(http);
      final TrackEditorController controller =
          container.read(trackEditorControllerProvider.notifier)
            ..setName('  Airfield Sprint  ')
            ..placeAt(_a)
            ..placeAt(_b)
            ..setTool(TrackEditorTool.corners)
            ..placeAt(_c);

      final String? id = await controller.publish();

      expect(id, 'track-new');
      expect(http.paths.take(2), <String>[
        '/api/v1/tracks',
        '/api/v1/tracks/track-new/configs',
      ]);

      final Map<String, Object?> track =
          http.writes[0].body! as Map<String, Object?>;
      expect(track['name'], 'Airfield Sprint');
      // Never claimed: `official` is the server's word for catalog data, and a
      // client that could set it would make the flag meaningless.
      expect(track.containsKey('official'), isFalse);
      // Not guessed from the corners either — apexes are not a driven line, so
      // the number would be short by however much sits between them.
      expect(track.containsKey('length_m'), isFalse);

      final Map<String, Object?> config =
          http.writes[1].body! as Map<String, Object?>;
      expect(config['name'], 'Main');
      expect(config['is_default'], isTrue);
      expect(config['start_line'], <double>[
        _a.latitude,
        _a.longitude,
        _b.latitude,
        _b.longitude,
      ]);
      expect(config['corners'], <List<double>>[
        <double>[_c.latitude, _c.longitude],
      ]);
      // Nothing placed, so the key is absent rather than an empty array.
      expect(config.containsKey('split_lines'), isFalse);
    });

    test('a refused track never sends a layout', () async {
      // The two rows are created in order and there is no combined endpoint,
      // so a config posted against a track that was refused would 404 against
      // an id that does not exist.
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 500),
      ]);
      final ProviderContainer container = _container(http);
      final TrackEditorController controller =
          container.read(trackEditorControllerProvider.notifier)
            ..setName('Airfield Sprint')
            ..placeAt(_a)
            ..placeAt(_b);

      expect(await controller.publish(), isNull);
      expect(http.paths, <String>['/api/v1/tracks']);
      expect(
        container.read(trackEditorControllerProvider).failure,
        isA<AppFailure>(),
      );
      expect(
        container.read(trackEditorControllerProvider).isPublishing,
        isFalse,
      );
    });
  });
}
