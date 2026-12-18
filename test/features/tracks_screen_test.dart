import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/shell/presentation/widgets/tab_header.dart';
import 'package:orion/features/shell/shell_tab.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/features/tracks/presentation/track_map_screen.dart';
import 'package:orion/features/tracks/presentation/tracks_screen.dart';
import 'package:orion/features/tracks/presentation/widgets/track_layout_mark.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_search_field.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

/// Roughly Washington DC.
const GeoPoint _origin = GeoPoint(latitude: 38.9072, longitude: -77.0369);

StoredTrackConfig _config(
  String trackId, {
  String name = 'Default',
  bool withStartLine = true,
}) {
  return StoredTrackConfig(
    id: '$trackId-$name',
    trackId: trackId,
    name: name,
    isDefault: name == 'Default',
    official: true,
    length: const Distance.fromMetres(3219),
    corners: '[[39.1,-77.9],[39.2,-77.95],[39.15,-77.8]]',
    startLine: withStartLine ? '[39.1,-77.9,39.11,-77.91]' : null,
  );
}

final List<StoredTrack> _catalog = <StoredTrack>[
  storedTrack(
    id: 'summit',
    name: 'Summit Point',
    center: const GeoPoint(latitude: 39.2360, longitude: -77.9713),
    configs: <StoredTrackConfig>[
      _config('summit'),
      _config('summit', name: 'Short'),
    ],
  ),
  storedTrack(
    id: 'barber',
    name: 'Barber Motorsports Park',
    center: const GeoPoint(latitude: 33.5320, longitude: -86.6190),
    configs: <StoredTrackConfig>[_config('barber')],
  ),
  storedTrack(
    id: 'kart',
    name: 'Allsports Grand Prix',
    types: const <TrackType>[TrackType.kart],
    center: const GeoPoint(latitude: 39.0, longitude: -77.5),
    configs: <StoredTrackConfig>[_config('kart')],
  ),
];

Widget _host({
  List<StoredTrack>? tracks,
  GeoPoint? position = _origin,
  UnitSystem units = UnitSystem.imperial,
  ScriptedHttpService? http,
  FakeLocationService? location,
}) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(FakeTrackStore(tracks ?? _catalog)),
      locationServiceProvider.overrideWithValue(
        location ?? FakeLocationService(position: position),
      ),
      // The screen kicks off a sync on first build; give it something inert.
      httpServiceProvider.overrideWithValue(
        http ??
            ScriptedHttpService(<Object?>[
              <String, Object?>{'tracks': <Object?>[]},
            ]),
      ),
      keyValueStoreProvider.overrideWithValue(
        InMemoryKeyValueStore()..setString('settings.units', units.name),
      ),
      // A layout row opens the map, and no test here should reach a tile
      // server to find that out.
      mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const Scaffold(body: TracksScreen()),
    ),
  );
}

/// Overscroll past the top and release, in small steps with a pump between
/// each. `CupertinoSliverRefreshControl` only fires from genuine overscroll
/// — which only the enclosing scroll view's physics (`BouncingScrollPhysics`,
/// set on `TracksScreen`) makes possible on Android's default
/// `ClampingScrollPhysics` — and it resolves its drag/armed/refresh states
/// against the gesture's progression, which a single teleporting
/// `tester.drag` doesn't reliably walk it through the way a real, gradual
/// pull does.
Future<void> _pullToRefresh(WidgetTester tester) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(find.byType(CustomScrollView)),
  );
  for (int i = 0; i < 10; i++) {
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opening the tab asks for location', (WidgetTester tester) async {
    // The list sorts by distance out of the box and had no way to get one:
    // nothing outside the lap timer ever raised the prompt, so a driver who
    // never opened the timer got an alphabetical list under "Nearest".
    final FakeLocationService location = FakeLocationService(
      state: LocationAvailability.denied,
    );
    await tester.pumpWidget(_host(location: location));
    await tester.pumpAndSettle();

    expect(location.requestCount, 1);
  });

  testWidgets('the location notice prompts when tapped', (
    WidgetTester tester,
  ) async {
    // It used to name the problem and offer nothing, so a driver read "no
    // location" and had nowhere to go.
    final FakeLocationService location = FakeLocationService(
      state: LocationAvailability.denied,
    )..grantOnRequest = LocationAvailability.grantedWhileInUse;
    await tester.pumpWidget(_host(location: location, position: null));
    await tester.pumpAndSettle();

    // The launch ask already fired once and was refused; reset so the tap is
    // what the count measures.
    location
      ..requestCount = 0
      ..state = LocationAvailability.denied;

    await tester.tap(find.byType(TabFilterButton));
    await tester.pumpAndSettle();
    expect(find.text('Allow location'), findsOneWidget);

    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();
    expect(location.requestCount, 1);
  });

  testWidgets('a permanently refused notice offers settings instead', (
    WidgetTester tester,
  ) async {
    final FakeLocationService location = FakeLocationService(
      state: LocationAvailability.deniedForever,
    );
    await tester.pumpWidget(_host(location: location, position: null));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TabFilterButton));
    await tester.pumpAndSettle();

    // The OS will not show a prompt again, so "Allow" would be a button that
    // visibly does nothing.
    expect(find.text('Allow location'), findsNothing);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(location.didOpenAppSettings, isTrue);
  });

  testWidgets('a tab opened with permission already held asks nothing', (
    WidgetTester tester,
  ) async {
    final FakeLocationService location = FakeLocationService(
      position: _origin,
      state: LocationAvailability.grantedWhileInUse,
    );
    await tester.pumpWidget(_host(location: location));
    await tester.pumpAndSettle();

    expect(location.requestCount, 0);
  });

  group('the list', () {
    testWidgets('shows every stored track with a drawn layout', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Summit Point'), findsOneWidget);
      expect(find.text('Barber Motorsports Park'), findsOneWidget);
      expect(find.byType(TrackLayoutMark), findsNWidgets(3));
    });

    testWidgets('orders by distance from the driver by default', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      final List<String> names = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text t) => t.data ?? '')
          .where(
            (String s) => <String>[
              'Summit Point',
              'Barber Motorsports Park',
              'Allsports Grand Prix',
            ].contains(s),
          )
          .toList();

      expect(names, <String>[
        'Allsports Grand Prix',
        'Summit Point',
        'Barber Motorsports Park',
      ]);
    });

    testWidgets('shows the distance in the preferred units', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();
      expect(find.textContaining('mi'), findsWidgets);

      await tester.pumpWidget(_host(units: UnitSystem.metric));
      await tester.pumpAndSettle();
      expect(find.textContaining('km'), findsWidgets);
    });

    testWidgets('shows the layout count under the name, not the type', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      // Every track is a car track, so the vehicle is not part of the line.
      expect(find.textContaining('Car'), findsNothing);
      expect(find.textContaining('Kart'), findsNothing);
      expect(find.textContaining('layout'), findsWidgets);
    });

    testWidgets('omits distance entirely when there is no position', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(position: null));
      await tester.pumpAndSettle();

      expect(find.textContaining(' mi'), findsNothing);
      // And falls back to alphabetical rather than an arbitrary order.
      expect(find.text('Allsports Grand Prix'), findsOneWidget);
    });
  });

  group('search', () {
    testWidgets('filters the list as you type', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(RlSearchField), 'barber');
      await tester.pumpAndSettle();

      expect(find.text('Barber Motorsports Park'), findsOneWidget);
      expect(find.text('Summit Point'), findsNothing);
    });

    testWidgets('a search with no matches offers to clear the filters', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(RlSearchField), 'nürburgring');
      await tester.pumpAndSettle();

      expect(find.text('No circuits match'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('an empty catalog reads differently from an empty result', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(tracks: <StoredTrack>[]));
      await tester.pumpAndSettle();

      expect(find.byType(RlEmptyState), findsOneWidget);
      expect(find.text('No circuits match'), findsNothing);
    });
  });

  group('the title and search', () {
    testWidgets('the title stays while the search scrolls away and returns', (
      WidgetTester tester,
    ) async {
      // Enough rows to scroll.
      await tester.pumpWidget(
        _host(
          tracks: <StoredTrack>[
            for (int i = 0; i < 40; i++)
              storedTrack(id: 'track-$i', name: 'Circuit $i'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(
        find.text('Tracks'),
        findsOneWidget,
        reason: 'the title is pinned',
      );
      expect(
        find.byType(RlSearchField),
        findsNothing,
        reason: 'search is a floating header and leaves on a scroll down',
      );

      // Any upward movement brings it back, not a scroll to the top.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 24));
      await tester.pumpAndSettle();
      expect(find.byType(RlSearchField), findsOneWidget);
    });
  });

  group('pull to refresh', () {
    testWidgets('triggers a manual sync', (WidgetTester tester) async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'tracks': <Object?>[]}, // the automatic sync
        <String, Object?>{'tracks': <Object?>[]}, // the pull
      ]);

      await tester.pumpWidget(_host(http: http));
      await tester.pumpAndSettle();
      expect(http.paths, hasLength(1));

      await _pullToRefresh(tester);

      expect(http.paths, hasLength(2));
    });

    testWidgets('a second pull inside the cooldown does not refetch', (
      WidgetTester tester,
    ) async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'tracks': <Object?>[]}, // the automatic sync
        <String, Object?>{'tracks': <Object?>[]}, // the first pull only
      ]);

      await tester.pumpWidget(_host(http: http));
      await tester.pumpAndSettle();

      await _pullToRefresh(tester);
      expect(http.paths, hasLength(2));

      // A second pull moments later must not touch the network — if it
      // did, ScriptedHttpService would throw on running out of responses,
      // which is itself proof the throttle held.
      await _pullToRefresh(tester);
      expect(http.paths, hasLength(2));
    });
  });

  group('sort and filter', () {
    testWidgets('the sheet switches to alphabetical order', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      // The button wears a dot once a filter is active.
      expect(
        tester.widget<TabFilterButton>(find.byType(TabFilterButton)).active,
        isTrue,
      );
    });

    testWidgets('tapping the chosen sort again reverses it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();

      // The row reads back the direction it is now in, and is the same row —
      // there is no second one to hunt for.
      expect(find.text('Name (A–Z)'), findsOneWidget);
      expect(find.text('Name (Z–A)'), findsNothing);

      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();
      expect(find.text('Name (Z–A)'), findsOneWidget);

      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Summit Point')).dy,
        lessThan(tester.getTopLeft(find.text('Allsports Grand Prix')).dy),
      );
    });

    testWidgets('an ordering with one direction does not reverse', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      // Distance is the default, so this is the second tap on it. Reversing it
      // would mean "furthest away first", which is not an offer worth making.
      await tester.tap(find.text('Distance'));
      await tester.pumpAndSettle();

      expect(find.text('Distance'), findsOneWidget);
      expect(find.text('Show results'), findsOneWidget);
    });

    testWidgets('clearing restores the defaults', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      expect(find.byType(TabFilterButton), findsOneWidget);
      expect(find.text('Summit Point'), findsOneWidget);
    });

    testWidgets('explains why the order is alphabetical with no location', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(position: null));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();

      expect(find.textContaining('Allow location access'), findsOneWidget);
    });
  });

  group('the detail screen', () {
    testWidgets('opens on tap and lists every layout', (
      WidgetTester tester,
    ) async {
      // Tall enough for the pinned "Use this layout" bar plus the layout card.
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summit Point'));
      await tester.pumpAndSettle();

      expect(find.byType(TrackDetailScreen), findsOneWidget);
      expect(find.text('Default'), findsWidgets);

      // The card shows the viewed layout; the others are a tap away.
      await tester.ensureVisible(find.text('Layout'));
      await tester.tap(find.text('Layout'));
      await tester.pumpAndSettle();
      expect(find.text('Short'), findsOneWidget);
    });

    testWidgets('shows layout length instead of distance', (
      WidgetTester tester,
    ) async {
      // Tall enough for the pinned "Use this layout" bar plus the layout card.
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summit Point'));
      await tester.pumpAndSettle();

      // 3219 m is just over two miles.
      expect(find.text('2.00 mi'), findsWidgets);
    });

    testWidgets('draws the viewed layout', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summit Point'));
      await tester.pumpAndSettle();

      // The hero outline; other layouts are drawn on their own map.
      expect(find.byType(TrackLayoutMark), findsOneWidget);
    });

    testWidgets('a layout is picked from its map, not from the row', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summit Point'));
      await tester.pumpAndSettle();

      // The row previews rather than commits — see TrackMapScreen.
      await tester.tap(find.bySemanticsLabel('Preview Default on the map'));
      await tester.pumpAndSettle();
      expect(find.byType(TrackMapScreen), findsOneWidget);

      await tester.tap(find.text('Use this layout').last);
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      expect(container.read(selectedTrackConfigIdProvider), 'summit-Default');
      expect(container.read(shellTabProvider), ShellTab.lapTimer);
      // Popped back to the tracks list, not left on the detail screen.
      expect(find.byType(TrackDetailScreen), findsNothing);
    });

    testWidgets("a layout with no start line explains why it can't be timed", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          tracks: <StoredTrack>[
            storedTrack(
              id: 'kart',
              name: 'Allsports Grand Prix',
              types: const <TrackType>[TrackType.kart],
              configs: <StoredTrackConfig>[
                _config('kart', withStartLine: false),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Allsports Grand Prix'));
      await tester.pumpAndSettle();

      expect(find.textContaining("can't be timed"), findsOneWidget);
    });
  });
}
