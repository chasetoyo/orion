import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const GeoPoint _summit = GeoPoint(latitude: 39.2360, longitude: -77.9713);

StoredTrackConfig _config({String? createdBy}) => StoredTrackConfig(
  id: 'config-1',
  trackId: 'track-1',
  name: 'Club',
  isDefault: true,
  official: createdBy == null,
  createdBy: createdBy,
  startLine: '[39.235,-77.971,39.2352,-77.9715]',
);

/// A track this driver created — a non-null user_id is the server's own answer
/// to "is this mine".
StoredTrack _ownedTrack() => storedTrack(
  id: 'track-1',
  name: 'Airfield Sprint',
  center: _summit,
  userId: 'user-1',
  configs: <StoredTrackConfig>[_config(createdBy: 'user-1')],
);

StoredTrack _seededTrack() => storedTrack(
  id: 'track-1',
  name: 'Summit Point',
  center: _summit,
  configs: <StoredTrackConfig>[_config()],
);

Widget _host(StoredTrack track) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[track]),
      ),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(position: _summit),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <String, Object?>{'sessions': <Object?>[]},
        ]),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
      linkServiceProvider.overrideWithValue(FakeLinkService()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const TrackDetailScreen(trackId: 'track-1'),
    ),
  );
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('More'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the layout in use offers to stop using it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_seededTrack()));
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(TrackDetailScreen)),
    );
    await container
        .read(selectedTrackConfigIdProvider.notifier)
        .select('config-1');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stop using'));
    await tester.pumpAndSettle();

    expect(container.read(selectedTrackConfigIdProvider), isNull);
    expect(find.text('Use this layout'), findsOneWidget);
  });

  testWidgets('a track I made offers edit and delete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_ownedTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);

    expect(find.text('Edit layout'), findsOneWidget);
    expect(find.text('Track name'), findsOneWidget);
    expect(find.text('Delete track'), findsOneWidget);
  });

  testWidgets('a seeded circuit offers neither', (WidgetTester tester) async {
    // The server would refuse both, and an action that always fails is worse
    // than no action.
    await tester.pumpWidget(_host(_seededTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);

    expect(find.text('Edit layout'), findsNothing);
    expect(find.text('Track name'), findsNothing);
    expect(find.text('Delete track'), findsNothing);
  });

  testWidgets('every track offers Add a layout', (WidgetTester tester) async {
    // The whole point: a driver at a seeded circuit running a layout the
    // catalog does not carry can add it.
    await tester.pumpWidget(_host(_seededTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);

    expect(find.text('Add a layout'), findsOneWidget);
  });

  testWidgets('deleting a track confirms in a sheet first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_ownedTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Delete track'));
    await tester.pumpAndSettle();

    expect(find.text('Delete this track?'), findsOneWidget);
  });

  testWidgets('a layout with sessions is locked and offers a copy', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final StoredTrack track = storedTrack(
      id: 'track-1',
      name: 'Airfield Sprint',
      center: _summit,
      userId: 'user-1',
      configs: <StoredTrackConfig>[
        StoredTrackConfig(
          id: 'config-1',
          trackId: 'track-1',
          name: 'Club',
          isDefault: true,
          official: false,
          createdBy: 'user-1',
          hasSessions: true,
          startLine: '[39.235,-77.971,39.2352,-77.9715]',
        ),
      ],
    );
    await tester.pumpWidget(_host(track));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Locked'));
    await tester.tap(find.text('Locked'));
    await tester.pumpAndSettle();

    expect(find.text('Copy as a new layout'), findsOneWidget);
  });

  testWidgets('track name reuses the wizard basics, track only', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_ownedTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Track name'));
    await tester.pumpAndSettle();

    expect(find.text('Track name'), findsOneWidget);
    expect(find.text('Airfield Sprint'), findsWidgets);
    // Vehicle is not offered: every track is a car track.
    expect(find.text('Vehicle'), findsNothing);
    // A layout is not part of renaming a track.
    expect(find.text('Layout name'), findsNothing);
    expect(find.text('Shape'), findsNothing);
    expect(find.text('Save'), findsOneWidget);
  });
}
