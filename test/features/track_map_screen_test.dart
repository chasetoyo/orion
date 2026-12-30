import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/shell/shell_tab.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/features/tracks/presentation/track_map_screen.dart';
import 'package:orion/features/tracks/presentation/tracks_screen.dart';
import 'package:orion/features/tracks/presentation/widgets/track_layout_mark.dart';
import 'package:orion/features/tracks/presentation/widgets/track_map_overlay.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/services/maps/map_tile_source.dart';
import 'package:orion/widgets/rl_app_bar.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_choice_row.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:orion/widgets/rl_map.dart';

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const GeoPoint _summit = GeoPoint(latitude: 39.2360, longitude: -77.9713);

StoredTrackConfig _config({
  String name = 'Default',
  String? corners = '[[39.235,-77.971],[39.238,-77.975],[39.233,-77.968]]',
  String? startLine = '[39.235,-77.971,39.2352,-77.9715]',
}) {
  return StoredTrackConfig(
    id: 'summit-$name',
    trackId: 'summit',
    name: name,
    isDefault: name == 'Default',
    official: true,
    length: const Distance.fromMetres(3219),
    corners: corners,
    startLine: startLine,
  );
}

StoredTrack _track({
  List<StoredTrackConfig>? configs,
  GeoPoint? center = _summit,
}) {
  return storedTrack(
    id: 'summit',
    name: 'Summit Point',
    center: center,
    configs: configs ?? <StoredTrackConfig>[_config(), _config(name: 'Short')],
  );
}

Widget _host({
  StoredTrack? track,
  required FakeMapTileSource tiles,
  FakeLinkService? links,
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[track ?? _track()]),
      ),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(position: _summit),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <String, Object?>{'tracks': <Object?>[]},
        ]),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      mapTileSourceProvider.overrideWithValue(tiles),
      linkServiceProvider.overrideWithValue(links ?? FakeLinkService()),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const Scaffold(body: TracksScreen()),
    ),
  );
}

/// Tracks list → the track's layouts → the first layout's map.
Future<void> _openMap(WidgetTester tester, {String layout = 'Default'}) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text('Summit Point'));
  await tester.pumpAndSettle();
  final Finder preview = find.bySemanticsLabel('Preview $layout on the map');
  if (preview.evaluate().isEmpty) {
    // Not the viewed layout: choose it from the picker first.
    await tester.ensureVisible(find.text('Layout'));
    await tester.tap(find.text('Layout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(layout).last);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.bySemanticsLabel('Preview $layout on the map'));
  await tester.pumpAndSettle();
}

/// Read from the app root rather than from a screen: a pushed opaque route
/// takes the one underneath out of the tree, so anything below the map is not
/// there to look up.
ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

/// Whether the map control holding [icon] can be actioned. It is always in the
/// column; only its enabled state changes.
bool _isEnabled(WidgetTester tester, Finder icon) =>
    tester
        .widget<RlIconButton>(
          find.ancestor(of: icon, matching: find.byType(RlIconButton)),
        )
        .onPressed !=
    null;

void main() {
  testWidgets('a layout row opens the map rather than selecting outright', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester);

    expect(find.byType(TrackMapScreen), findsOneWidget);
    // The layout row used to commit on tap; nothing is chosen until the map
    // says so.
    expect(_container(tester).read(selectedTrackConfigIdProvider), isNull);
  });

  testWidgets('the layout picker draws each layout beside its name', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(tiles: FakeMapTileSource()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Summit Point'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Layout'));
    await tester.tap(find.text('Layout'));
    await tester.pumpAndSettle();

    for (final String name in <String>['Default', 'Short']) {
      final Finder mark = find.descendant(
        of: find.widgetWithText(RlChoiceRow, name),
        matching: find.byType(TrackLayoutMark),
      );
      expect(tester.widget<TrackLayoutMark>(mark).config?.id, 'summit-$name');
    }
  });

  testWidgets('the map keeps clear of the title and the button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(tiles: FakeMapTileSource()));
    await _openMap(tester);

    final Rect map = tester.getRect(find.byType(RlMap));
    expect(
      map.top - tester.getRect(find.byType(RlAppBar)).bottom,
      AppSpacing.lg,
    );
    expect(
      tester.getRect(find.byType(RlButton)).top - map.bottom,
      AppSpacing.lg,
    );
  });

  testWidgets('the map draws the layout over the tiles it asked for', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester);

    expect(find.byType(RlMap), findsOneWidget);
    expect(find.byType(TrackMapOverlay), findsOneWidget);
    expect(tiles.requested, isNotEmpty);

    // Framed on the circuit, not on the world: a whole-earth view would be
    // zoom 0, and the layout a speck.
    expect(
      tiles.requested.every((MapTile tile) => tile.zoom >= 12),
      isTrue,
      reason: 'a 3km circuit should open at street zoom',
    );
  });

  testWidgets('the tiles are credited, and the notice opens the licence', (
    WidgetTester tester,
  ) async {
    // Attribution is a condition of using OpenStreetMap's tiles, so this is a
    // licensing requirement rather than a nicety.
    final FakeLinkService links = FakeLinkService();
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles, links: links));
    await _openMap(tester);

    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

    await tester.tap(find.text('© OpenStreetMap contributors'));
    await tester.pumpAndSettle();
    expect(links.opened, <Uri>[tiles.copyright]);
  });

  testWidgets('using the layout selects it and switches to the Timer tab', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester, layout: 'Short');

    await tester.tap(find.text('Use this layout').last);
    await tester.pumpAndSettle();

    final ProviderContainer container = _container(tester);
    expect(container.read(selectedTrackConfigIdProvider), 'summit-Short');
    expect(container.read(shellTabProvider), ShellTab.lapTimer);
    // Popped past the map *and* the layout list, back to the shell.
    expect(find.byType(TrackMapScreen), findsNothing);
    expect(find.byType(TrackDetailScreen), findsNothing);
  });

  testWidgets('the layout in use can be let go, staying on the map', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester);
    final ProviderContainer container = _container(tester);
    await container
        .read(selectedTrackConfigIdProvider.notifier)
        .select('summit-Default');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stop using'));
    await tester.pumpAndSettle();

    expect(container.read(selectedTrackConfigIdProvider), isNull);
    expect(find.byType(TrackMapScreen), findsOneWidget);
    expect(find.text('Use this layout'), findsOneWidget);
  });

  testWidgets('going back leaves the selection alone', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester);

    // The header's is the only way back; the bottom bar holds one decision.
    expect(find.text('Back'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    // Back to the layouts, so another one can be looked at.
    expect(find.byType(TrackDetailScreen), findsOneWidget);
    expect(find.byType(TrackMapScreen), findsNothing);
    expect(_container(tester).read(selectedTrackConfigIdProvider), isNull);
  });

  testWidgets('panning offers a way back to the opening framing', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles));
    await _openMap(tester);

    // The control keeps its slot and greys out instead of appearing on the
    // first pan. Adding a button to the stack mid-gesture moved every other
    // control in it out from under the finger.
    final Finder recentre = find.byIcon(Icons.filter_center_focus_rounded);
    expect(recentre, findsOneWidget);
    expect(
      _isEnabled(tester, recentre),
      isFalse,
      reason: 'nothing to recentre until the camera has been moved',
    );

    await tester.drag(find.byType(RlMap), const Offset(-60, -40));
    await tester.pumpAndSettle();
    expect(_isEnabled(tester, recentre), isTrue);

    await tester.tap(recentre);
    await tester.pumpAndSettle();
    expect(_isEnabled(tester, recentre), isFalse);
  });

  testWidgets('the dark theme dims the tiles rather than dropping them', (
    WidgetTester tester,
  ) async {
    // Raster tiles are drawn for a light background, so the dark theme lays a
    // scrim over them. The layout has to stay on top of it, not under.
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(_host(tiles: tiles, theme: AppTheme.dark()));
    await _openMap(tester);

    expect(find.byType(RlMap), findsOneWidget);
    expect(find.byType(TrackMapOverlay), findsOneWidget);
    expect(tiles.requested, isNotEmpty);
  });

  testWidgets('a layout with no shape yet still draws its lines', (
    WidgetTester tester,
  ) async {
    // Every track authored in the editor lands here: timing lines and no
    // outline until a lap has been driven and backfilled. Drawing nothing
    // would be a lie — the lines are the track.
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(
      _host(
        tiles: tiles,
        track: _track(configs: <StoredTrackConfig>[_config(corners: null)]),
      ),
    );
    await _openMap(tester);

    expect(find.byType(RlMap), findsOneWidget);
    expect(find.byType(TrackMapOverlay), findsOneWidget);
    expect(
      find.text('The outline appears after your first lap here.'),
      findsOneWidget,
    );
    expect(find.text('Use this layout'), findsOneWidget);
  });

  testWidgets('a layout with no geometry at all falls back to the venue', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(
      _host(
        tiles: tiles,
        track: _track(
          configs: <StoredTrackConfig>[_config(corners: null, startLine: null)],
        ),
      ),
    );
    await _openMap(tester);

    // Nothing to draw, but the track's own position still puts the map in the
    // right place.
    expect(find.byType(RlMap), findsOneWidget);
    expect(find.byType(TrackMapOverlay), findsNothing);
    expect(find.text('Use this layout'), findsOneWidget);
  });

  testWidgets('a layout with nowhere to put it says so and still selects', (
    WidgetTester tester,
  ) async {
    final FakeMapTileSource tiles = FakeMapTileSource();
    await tester.pumpWidget(
      _host(
        tiles: tiles,
        track: _track(
          center: null,
          configs: <StoredTrackConfig>[_config(corners: null, startLine: null)],
        ),
      ),
    );
    await _openMap(tester);

    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(tiles.requested, isEmpty);

    // A layout the catalog can't place is still a layout worth timing.
    await tester.tap(find.text('Use this layout').last);
    await tester.pumpAndSettle();
    expect(
      _container(tester).read(selectedTrackConfigIdProvider),
      'summit-Default',
    );
  });
}
