import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/track_editor_target.dart';
import 'package:orion/features/tracks/presentation/track_editor_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_chip.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_pressable.dart';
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

/// A control by the name a screen reader would announce.
///
/// [find.bySemanticsLabel] does not reach these: the app's pressables label
/// themselves without merging their children, so a control wrapping text keeps
/// the text's own nodes and the wrapper's label is not what the matcher sees.
/// `.first` because an [RlIconButton] is itself an [RlPressable] carrying the
/// same label, so a bare predicate matches the pair.
Finder _control(String label) => find
    .byWidgetPredicate(
      (Widget widget) => switch (widget) {
        RlIconButton(:final String semanticLabel) => semanticLabel == label,
        RlPressable(:final String? semanticLabel) => semanticLabel == label,
        _ => false,
      },
    )
    .first;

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

  testWidgets('the prompt says what the next tap does', (
    WidgetTester tester,
  ) async {
    // A start line takes two taps, and nothing else on the screen says so.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    expect(find.text('Step 1 of 4'.toUpperCase()), findsOneWidget);
    expect(find.text('Tap one edge of the start line.'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(RlMap)));
    await tester.pumpAndSettle();

    expect(find.text('Now tap the other edge.'), findsOneWidget);
  });

  testWidgets('there is no way past step 1 without a start line', (
    WidgetTester tester,
  ) async {
    // It is what a lap is measured between. The dead button is the message.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Tap one edge of the start line.'), findsOneWidget);

    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Most circuits finish where they start.'), findsOneWidget);
  });

  testWidgets('step 2 leaves a circuit alone unless a line is asked for', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();
    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // A tap before the question is answered must not draw anything.
    await tester.tapAt(
      tester.getCenter(find.byType(RlMap)) + const Offset(0, -70),
    );
    await tester.pumpAndSettle();
    expect(find.text('Most circuits finish where they start.'), findsOneWidget);

    await tester.tap(find.text('Place a line'));
    await tester.pumpAndSettle();
    expect(find.text('Tap one edge of the finish line.'), findsOneWidget);
  });

  testWidgets('tapping a placed mark selects it rather than placing another', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    final Offset post = tester.getCenter(find.byType(RlMap));
    await tester.tapAt(post);
    await tester.pumpAndSettle();
    await tester.tapAt(post + const Offset(60, 0));
    await tester.pumpAndSettle();

    // The next tap lands back on the first post. Before, every tap placed.
    await tester.tapAt(post);
    await tester.pumpAndSettle();

    expect(find.text('Start line'), findsWidgets);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('undo takes back the last mark', (WidgetTester tester) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await _placeStartLine(tester);
    expect(find.text('Drag either post to adjust.'), findsOneWidget);

    await tester.tap(_control('Undo the last change'));
    await tester.pumpAndSettle();

    expect(find.text('Drag either post to adjust.'), findsNothing);
  });

  testWidgets('deleting is reachable from the selection', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    final Offset post = tester.getCenter(find.byType(RlMap));
    await _placeStartLine(tester);
    await tester.tapAt(post);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Tap one edge of the start line.'), findsOneWidget);
  });

  testWidgets('restart clears the step it is on, and nothing else', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();
    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Same as start'));
    await tester.pumpAndSettle();

    final Offset centre = tester.getCenter(find.byType(RlMap));
    await tester.tapAt(centre + const Offset(0, -80));
    await tester.pumpAndSettle();
    await tester.tapAt(centre + const Offset(60, -80));
    await tester.pumpAndSettle();
    expect(find.text('One split placed.'), findsOneWidget);

    await tester.tap(_control('Start this step again'));
    await tester.pumpAndSettle();
    expect(find.text('Tap one edge of a sector split.'), findsOneWidget);

    // The start line two steps back is untouched.
    await tester.tap(_control('Back'));
    await tester.pumpAndSettle();
    await tester.tap(_control('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Drag either post to adjust.'), findsOneWidget);
  });

  testWidgets('leaving with marks placed asks first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tapAt(tester.getCenter(find.byType(RlMap)));
    await tester.pump();
    await tester.tap(_control('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this track?'), findsOneWidget);
  });

  testWidgets('an empty editor leaves without asking', (
    WidgetTester tester,
  ) async {
    // Nothing drawn is not a decision worth interrupting.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();

    await tester.tap(_control('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this track?'), findsNothing);
  });

  testWidgets('back steps back before it leaves, with the step intact', (
    WidgetTester tester,
  ) async {
    // Back is the only way to a finished step now, so it has to arrive at one
    // that still holds what was placed on it.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();
    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.tap(_control('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this track?'), findsNothing);
    expect(find.text('Drag either post to adjust.'), findsOneWidget);
  });

  testWidgets('the chrome fits a small phone, in both themes', (
    WidgetTester tester,
  ) async {
    // The header carries a step number, a title and two controls on one row,
    // and the prompt a hint over two buttons. Both are the kind of thing that
    // fits fine on the developer's device and overflows on a 360pt phone.
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
    ]) {
      // A fresh tree per theme. Pumping the second host straight over the
      // first reuses the ProviderScope's element, and with it the draft the
      // light pass had already walked to step 2.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_host(const NewTrack(), theme: theme));
      await tester.pumpAndSettle();

      final Offset post = tester.getCenter(find.byType(RlMap));
      await _placeStartLine(tester);
      await tester.tapAt(post);
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Same as start'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('step 4 takes both vehicle types at once', (
    WidgetTester tester,
  ) async {
    // A karting circuit inside a road course is one venue driven two ways.
    await tester.pumpWidget(_host(const NewTrack()));
    await tester.pumpAndSettle();
    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Same as start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(_chip(tester, 'Car').selected, isTrue);
    expect(_chip(tester, 'Kart').selected, isFalse);

    await tester.tap(find.text('Kart'));
    await tester.pumpAndSettle();
    expect(_chip(tester, 'Car').selected, isTrue);
    expect(_chip(tester, 'Kart').selected, isTrue);

    // Both can come off, and the save goes dead rather than the taps being
    // ignored.
    await tester.enterText(find.byType(RlTextField).first, 'Airfield Sprint');
    await tester.pump();
    await tester.tap(find.text('Car'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kart'));
    await tester.pumpAndSettle();

    expect(_chip(tester, 'Car').selected, isFalse);
    expect(
      tester
          .widget<RlButton>(find.widgetWithText(RlButton, 'Save track'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('saving leaves the screen the editor was opened from standing', (
    WidgetTester tester,
  ) async {
    // The whole flow, from the screen that pushed the editor: place, name,
    // save. One route goes on the stack and one comes off — a second pop takes
    // the caller with it and strands the driver with nothing to go back to.
    await tester.pumpWidget(_flowHost());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Draw a track'));
    await tester.pumpAndSettle();

    await _placeStartLine(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Same as start'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(RlTextField).first, 'Airfield Sprint');
    await tester.pump();

    // Naming it is the last thing left to decide, so the button under the name
    // finishes: there is no review step between them.
    await tester.tap(find.text('Save track'));
    await tester.pumpAndSettle();

    expect(find.byType(_Caller), findsOneWidget);
    expect(find.text('created track-new'), findsOneWidget);
  });
}

RlChip _chip(WidgetTester tester, String label) => tester.widget<RlChip>(
  find.byWidgetPredicate(
    (Widget widget) => widget is RlChip && widget.label == label,
  ),
);

/// Two taps in open ground, which is one start line.
Future<void> _placeStartLine(WidgetTester tester) async {
  final Offset centre = tester.getCenter(find.byType(RlMap));
  await tester.tapAt(centre);
  await tester.pumpAndSettle();
  await tester.tapAt(centre + const Offset(60, 0));
  await tester.pumpAndSettle();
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
