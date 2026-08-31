import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/tracks/application/track_editor_target.dart';
import 'package:orion/features/tracks/presentation/track_editor_details_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_notice.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

Widget _host(
  TrackEditorTarget target, {
  bool failing = false,
  List<StoredTrack> tracks = const <StoredTrack>[],
}) {
  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(FakeTrackStore(tracks)),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[
          if (failing)
            const NetworkFailure()
          else ...<Object?>[
            <String, Object?>{'id': 'track-new', 'name': 'Airfield Sprint'},
            <String, Object?>{
              'id': 'config-new',
              'track_id': 'track-new',
              'name': 'Main',
            },
            <String, Object?>{'tracks': <Object?>[]},
          ],
        ]),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: TrackEditorDetailsScreen(target: target),
    ),
  );
}

void main() {
  testWidgets('a new track asks for both names', (WidgetTester tester) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    expect(find.text('TRACK NAME'), findsOneWidget);
    expect(find.text('LAYOUT NAME'), findsOneWidget);
  });

  testWidgets('a new layout asks only for the layout name', (
    WidgetTester tester,
  ) async {
    // The track is already named; asking again would invite two names for it.
    await tester.pumpWidget(_host(const NewConfig('track-1')));
    await tester.pumpAndSettle();

    expect(find.text('TRACK NAME'), findsNothing);
    expect(find.text('LAYOUT NAME'), findsOneWidget);
  });

  testWidgets('editing a track asks for its name and types, not a layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const EditTrack('track-1')));
    await tester.pumpAndSettle();

    expect(find.text('TRACK NAME'), findsOneWidget);
    expect(find.text('Used for'), findsOneWidget);
    expect(find.text('LAYOUT NAME'), findsNothing);
  });

  testWidgets('editing a track opens on the name it already has', (
    WidgetTester tester,
  ) async {
    // The catalog is read after the first frame, so a field built from the
    // state alone showed the hint and looked like an unnamed track.
    await tester.pumpWidget(
      _host(
        const EditTrack('track-1'),
        tracks: <StoredTrack>[
          storedTrack(
            id: 'track-1',
            name: 'Airfield Sprint',
            types: <TrackType>[TrackType.kart],
            userId: 'me',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Airfield Sprint'), findsOneWidget);
  });

  testWidgets('a track is filed under car or kart, and never RC', (
    WidgetTester tester,
  ) async {
    // Nobody stands beside an RC circuit placing a start line on a phone.
    await tester.pumpWidget(_host(const EditTrack('track-1')));
    await tester.pumpAndSettle();

    expect(find.text('Car'), findsOneWidget);
    expect(find.text('Kart'), findsOneWidget);
    expect(find.text('RC'), findsNothing);
  });

  testWidgets('a failed save reports inline and stays put', (
    WidgetTester tester,
  ) async {
    // Errors appear next to whatever produced them, never as a dialog.
    await tester.pumpWidget(_host(const EditTrack('track-1'), failing: true));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(RlTextField).first, 'Airfield Sprint');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(RlNotice), findsOneWidget);
    expect(find.byType(TrackEditorDetailsScreen), findsOneWidget);
  });
}
