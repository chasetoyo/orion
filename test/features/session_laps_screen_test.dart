import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/session_delta_screen.dart';
import 'package:orion/features/sessions/presentation/session_laps_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  /// The two laps the segment matrix fixture covers, in the order they were
  /// driven. Lap 7 is quicker overall; lap 3 owns the middle segment, so the
  /// ideal is a lap neither of them drove.
  Future<void> seedLaps() async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(
          lapNumber: 3,
          id: 'lap-3',
          durationMs: 88_940,
          quality: 'clean',
        ),
      ),
      ApiLap.fromJson(
        lapJson(
          lapNumber: 7,
          id: 'lap-7',
          durationMs: 88_412,
          quality: 'clean',
        ),
      ),
    ]);
  }

  Widget host({Object? segments, Object? delta}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              '/segments': segments ?? segmentsJson(),
              '/delta': delta ?? deltaJson(),
            },
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionLapsScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('every lap carries its segment times and its delta', (
    WidgetTester tester,
  ) async {
    await seedLaps();

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('1:28.940'), findsOneWidget);
    expect(find.text('1:28.412'), findsOneWidget);
    // Full precision here, unlike the summary's chart: a splits table is read
    // to work out where a couple of hundredths went.
    expect(find.text('30.000'), findsOneWidget); // lap 3, segment 1
    // The best in a segment appears twice — once on the lap that set it and
    // once on the ideal row assembled from every record.
    expect(find.text('29.000'), findsNWidgets(2));
    expect(find.text('+0.53'), findsOneWidget); // lap 3 against lap 7
  });

  testWidgets('three segments fit a phone without scrolling sideways', (
    WidgetTester tester,
  ) async {
    // What a set of authored split lines produces, which is the case the
    // column widths are sized for. A table that has to be dragged to reach the
    // delta on the commonest layout is a table nobody reads the delta on.
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await seedLaps();

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(
      tester.getBottomRight(find.text('DELTA')).dx,
      lessThanOrEqualTo(375),
    );
  });

  testWidgets('the ideal is the records added up, not any lap driven', (
    WidgetTester tester,
  ) async {
    await seedLaps();

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // 29.412 + 29.000 + 29.500, taken from two different laps.
    expect(find.text('Ideal'), findsOneWidget);
    expect(find.text('1:27.912'), findsOneWidget);
  });

  testWidgets('a lap that has no segment record is left out of the ideal', (
    WidgetTester tester,
  ) async {
    // A matrix missing a column cannot be summed into a target: the total
    // would be quicker than any real lap because it is short of a stretch of
    // track, not because anyone drove it.
    final Map<String, Object?> partial = segmentsJson();
    partial['segment_count'] = 4;

    await seedLaps();

    await tester.pumpWidget(host(segments: partial));
    await tester.pumpAndSettle();

    expect(find.text('Ideal'), findsNothing);
    // The laps themselves still read, with the missing column struck out.
    expect(find.text('1:28.412'), findsOneWidget);
  });

  testWidgets('a layout with no segments says so about the track', (
    WidgetTester tester,
  ) async {
    await seedLaps();

    await tester.pumpWidget(
      host(
        segments: <String, Object?>{
          'session_id': sessionId,
          'segment_count': 0,
          'segments': <Object?>[],
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('no split lines or corners recorded'),
      findsOneWidget,
    );
    // Not a failure, and not an empty screen: the lap times are local and are
    // the reason to be here at all.
    expect(find.text('Something went wrong'), findsNothing);
    expect(find.text('1:28.412'), findsOneWidget);
  });

  testWidgets('tapping a clean lap opens its playback', (
    WidgetTester tester,
  ) async {
    await seedLaps();

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('1:28.412'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsOneWidget);
  });

  testWidgets('a lap the classifier threw out explains itself instead', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(
          lapNumber: 3,
          id: 'lap-3',
          durationMs: 88_940,
          quality: 'clean',
        ),
      ),
      ApiLap.fromJson(
        lapJson(
          lapNumber: 7,
          id: 'lap-7',
          durationMs: 88_412,
          quality: 'traffic',
          qualityReason: 'segment 3 was 4.1s slower than the median',
        ),
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('1:28.412'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining('lost to something other than'), findsOneWidget);
    expect(
      find.text('segment 3 was 4.1s slower than the median'),
      findsOneWidget,
    );
  });

  testWidgets('the comparison picker opens the two laps on one map', (
    WidgetTester tester,
  ) async {
    await seedLaps();

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Compare two laps'));
    await tester.pumpAndSettle();

    // The second wheel names its own role, so neither column needs a heading
    // and the pair reads as one sentence.
    expect(find.text('Lap 7'), findsOneWidget);
    expect(find.text('vs lap 3'), findsOneWidget);

    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();

    expect(find.byType(SessionDeltaScreen), findsOneWidget);
  });

  testWidgets('one clean lap is nothing to compare against', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(
          lapNumber: 7,
          id: 'lap-7',
          durationMs: 88_412,
          quality: 'clean',
        ),
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // A row that ignores a tap reads as broken, so there is no row.
    expect(find.text('Compare two laps'), findsNothing);
  });
}
