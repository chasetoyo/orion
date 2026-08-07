import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/track_editor_target.dart';
import 'package:orion/features/tracks/presentation/track_editor_details_screen.dart';
import 'package:orion/features/tracks/presentation/track_editor_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const GeoPoint _here = GeoPoint(latitude: 39.2360, longitude: -77.9713);

Widget _host(TrackEditorTarget target, {ThemeData? theme}) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(position: _here),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <String, Object?>{'tracks': <Object?>[]},
        ]),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
      linkServiceProvider.overrideWithValue(FakeLinkService()),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: TrackEditorScreen(target: target),
    ),
  );
}

GeoBounds _boundsOf(WidgetTester tester) =>
    tester.widget<RlMap>(find.byType(RlMap)).bounds;

void main() {
  testWidgets('placing a mark does not re-frame the map', (
    WidgetTester tester,
  ) async {
    // RlMap re-frames whenever its bounds change identity. Recomputing them
    // from the draft meant the map jumped out from under the finger on every
    // single tap.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    final GeoBounds before = _boundsOf(tester);
    await tester.tapAt(
      tester.getCenter(find.byType(RlMap)) + const Offset(30, 30),
    );
    await tester.pump();

    expect(_boundsOf(tester), before);
  });

  testWidgets('Next opens the details screen', (WidgetTester tester) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.byType(TrackEditorDetailsScreen), findsOneWidget);
  });

  testWidgets('the dock says what the next tap does', (
    WidgetTester tester,
  ) async {
    // The hint copy has been in the ARB since the editor was written and
    // nothing rendered it, so the screen never explained that a start line
    // takes two taps.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    expect(find.text('Tap one edge of the start line.'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(RlMap)));
    await tester.pumpAndSettle();

    expect(find.text('Now tap the other edge.'), findsOneWidget);
  });

  testWidgets('tapping a placed mark selects it rather than placing another', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Corners'));
    await tester.pumpAndSettle();

    final Offset apex = tester.getCenter(find.byType(RlMap));
    await tester.tapAt(apex);
    await tester.pumpAndSettle();
    expect(find.text('1 corner'), findsOneWidget);

    // The second tap lands on the first apex. Before, every tap placed, and
    // the only way to reach a mark again was the rail.
    await tester.tapAt(apex);
    await tester.pumpAndSettle();

    expect(find.text('Corner 1'), findsOneWidget);
    expect(find.text('1 corner'), findsOneWidget);
  });

  testWidgets('undo takes back the last mark', (WidgetTester tester) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Corners'));
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getCenter(find.byType(RlMap)) + const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 corner'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Undo the last change'));
    await tester.pumpAndSettle();

    expect(find.text('1 corner'), findsNothing);
  });

  testWidgets('deleting is reachable from the selection, not a rail', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Corners'));
    await tester.pumpAndSettle();

    final Offset apex = tester.getCenter(find.byType(RlMap));
    await tester.tapAt(apex);
    await tester.pumpAndSettle();
    await tester.tapAt(apex);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('1 corner'), findsNothing);
  });

  testWidgets('leaving with marks placed asks first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tapAt(tester.getCenter(find.byType(RlMap)));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this track?'), findsOneWidget);
  });

  testWidgets('an empty editor leaves without asking', (
    WidgetTester tester,
  ) async {
    // Nothing drawn is not a decision worth interrupting.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this track?'), findsNothing);
  });

  testWidgets('the dock fits a small phone, in both themes', (
    WidgetTester tester,
  ) async {
    // The selection strip carries a mark name and two buttons on one row, and
    // the tool dock four labelled segments. Both are the kind of thing that
    // fits fine on the developer's device and overflows on a 360pt phone.
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
    ]) {
      await tester.pumpWidget(_host(const NewTrack(), theme: theme));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Corners'));
      await tester.pumpAndSettle();

      final Offset apex = tester.getCenter(find.byType(RlMap));
      await tester.tapAt(apex);
      await tester.pumpAndSettle();
      await tester.tapAt(apex);
      await tester.pumpAndSettle();

      expect(find.text('Corner 1'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('saving leaves the screen the editor was opened from standing', (
    WidgetTester tester,
  ) async {
    // The whole flow, from the screen that pushed the editor: draw, name, save.
    // Two routes go on the stack and two have to come off — a third pop takes
    // the caller with them and strands the driver with nothing to go back to.
    await tester.pumpWidget(_flowHost());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Draw a track'));
    await tester.pumpAndSettle();

    final Offset centre = tester.getCenter(find.byType(RlMap));
    await tester.tapAt(centre);
    await tester.pumpAndSettle();
    await tester.tapAt(centre + const Offset(40, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(RlTextField).first, 'Airfield Sprint');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(_Caller), findsOneWidget);
    expect(find.text('created track-new'), findsOneWidget);
  });
}

/// The editor opened the way every caller opens it: pushed from a screen that
/// wants the new track's id back.
Widget _flowHost() {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(position: _here),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          <String, Object?>{'id': 'track-new', 'name': 'Airfield Sprint'},
          <String, Object?>{
            'id': 'config-new',
            'track_id': 'track-new',
            'name': 'Main',
          },
          <String, Object?>{'tracks': <Object?>[]},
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
      home: const _Caller(),
    ),
  );
}

class _Caller extends StatefulWidget {
  const _Caller();

  @override
  State<_Caller> createState() => _CallerState();
}

class _CallerState extends State<_Caller> {
  String? _created;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextButton(
              onPressed: () async {
                final String? created = await Navigator.of(
                  context,
                ).push<String?>(TrackEditorScreen.route(const NewTrack()));
                if (mounted) setState(() => _created = created);
              },
              child: const Text('Draw a track'),
            ),
            Text('created ${_created ?? '-'}'),
          ],
        ),
      ),
    );
  }
}
