import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/tracks/application/track_wizard_controller.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/features/tracks/presentation/track_layout_edit_screen.dart';
import 'package:orion/features/tracks/presentation/widgets/wizard_map.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_list_row.dart';

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/track_fixtures.dart';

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

Widget _host(
  StoredTrack track, {
  List<StoredSession> sessions = const <StoredSession>[],
}) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[track]),
      ),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(sessions)),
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

/// [count] sessions a day apart; the highest number is the newest.
List<StoredSession> _sessions(int count) => <StoredSession>[
  for (int day = 1; day <= count; day++)
    StoredSession(
      id: 'session-$day',
      userId: 'user-1',
      trackConfigId: 'config-1',
      trackName: 'Drive $day',
      startedAt: DateTime.utc(2026, 5, day, 10),
    ),
];

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('More'));
  await tester.pumpAndSettle();
}

/// The edit page of a layout that has an outline, so the map is on it.
Future<void> _openDrivenLayout(WidgetTester tester) async {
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
        sampleDrivingLine: jsonEncode(sampleDrivingLineJson),
      ),
    ],
  );
  await tester.pumpWidget(_host(track));
  await tester.pumpAndSettle();
  final NavigatorState navigator = tester.state<NavigatorState>(
    find.byType(Navigator),
  );
  unawaited(
    navigator.push(
      TrackLayoutEditScreen.route(
        const EditLayoutWizard('track-1', 'config-1'),
      ),
    ),
  );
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

  for (final StoredTrack track in <StoredTrack>[
    _ownedTrack(),
    _seededTrack(),
  ]) {
    testWidgets('${track.name} with no sessions still heads the section', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(track));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('No sessions recorded on this track yet.'),
        100,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Sessions'), findsOneWidget);
    });
  }

  testWidgets('sessions start above the bar and run on past it', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 62, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_seededTrack(), sessions: _sessions(3)));
    await tester.pumpAndSettle();

    // Newest first, and the second row shows, so the list reads as going on.
    expect(
      tester.getTopLeft(find.text('Drive 2')).dy,
      allOf(
        greaterThan(tester.getTopLeft(find.text('Drive 3')).dy),
        lessThan(tester.getBottomLeft(find.byType(ListView)).dy),
      ),
    );
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('sessions come ten at a time', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(402, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_seededTrack(), sessions: _sessions(12)));
    await tester.pumpAndSettle();

    expect(find.textContaining('Drive '), findsNWidgets(10));
    expect(find.text('Drive 2'), findsNothing);

    await tester.tap(find.text('Show more'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Drive '), findsNWidgets(12));
    expect(find.text('Show more'), findsNothing);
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
    expect(find.textContaining('Your sessions'), findsNothing);
  });

  testWidgets('deleting a track says what becomes of its sessions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_ownedTrack(), sessions: _sessions(1)));
    await tester.pumpAndSettle();
    await _openMenu(tester);
    await tester.tap(find.text('Delete track'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Your sessions here are kept'), findsOneWidget);
  });

  testWidgets('renaming a layout keeps Save whole above the keyboard', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 62)
      ..viewInsets = const FakeViewPadding(bottom: 302);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_ownedTrack()));
    await tester.pumpAndSettle();
    await _openMenu(tester);
    await tester.tap(find.text('Edit layout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();

    final ScrollableState body = tester.state<ScrollableState>(
      find
          .ancestor(of: find.text('Save'), matching: find.byType(Scrollable))
          .first,
    );
    expect(body.position.maxScrollExtent, 0);
    expect(
      tester.getBottomLeft(find.byType(RlButton).last).dy,
      lessThanOrEqualTo(874 - 302),
    );
  });

  // (size, safe area top, safe area bottom): iPhone SE to Pro Max.
  for (final (Size size, double top, double bottom)
      in const <(Size, double, double)>[
        (Size(375, 667), 20, 0),
        (Size(402, 874), 62, 34),
        (Size(440, 956), 62, 34),
      ]) {
    testWidgets('edit layout fills a $size screen without scrolling', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..padding = FakeViewPadding(top: top, bottom: bottom);
      addTearDown(tester.view.reset);
      await _openDrivenLayout(tester);

      final ScrollableState page = tester.state<ScrollableState>(
        find
            .ancestor(
              of: find.text('Delete layout'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(page.position.maxScrollExtent, 0);
      expect(
        tester.getBottomLeft(find.byType(RlGroup).last).dy,
        moreOrLessEquals(size.height - bottom - AppSpacing.lg),
      );
      expect(
        tester.getSize(find.byType(FramedWizardMap)).height,
        greaterThanOrEqualTo(200),
      );
    });
  }

  testWidgets('edit layout scrolls when large text leaves no room', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(375, 667)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _openDrivenLayout(tester);

    expect(tester.getSize(find.byType(FramedWizardMap)).height, 200);
    await tester.ensureVisible(find.text('Delete layout'));
    await tester.pumpAndSettle();
    expect(find.text('Delete layout').hitTestable(), findsOneWidget);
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

    await tester.tap(find.text('Copy as a new layout'));
    await tester.pumpAndSettle();
    // What a save and its sync leave behind.
    final Element page = tester.element(find.byType(TrackLayoutEditScreen));
    (ProviderScope.containerOf(page).read(trackStoreProvider) as FakeTrackStore)
        .put(
          storedTrack(
            id: 'track-1',
            name: 'Airfield Sprint',
            center: _summit,
            userId: 'user-1',
            configs: <StoredTrackConfig>[
              ...track.configs,
              const StoredTrackConfig(
                id: 'config-2',
                trackId: 'track-1',
                name: 'Club v2',
                isDefault: false,
                official: false,
                createdBy: 'user-1',
              ),
            ],
          ),
        );
    // The sync lands while the editor is still up.
    await tester.pumpAndSettle();
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    expect(find.text('Club v2'), findsOneWidget);
    expect(find.text('Club'), findsNothing);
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
