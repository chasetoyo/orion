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

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const GeoPoint _here = GeoPoint(latitude: 39.2360, longitude: -77.9713);

Widget _host(TrackEditorTarget target) {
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
      theme: AppTheme.light(),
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

    await tester.tap(find.bySemanticsLabel('Next'));
    await tester.pumpAndSettle();

    expect(find.byType(TrackEditorDetailsScreen), findsOneWidget);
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
}
