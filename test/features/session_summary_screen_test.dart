import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/lap_times_screen.dart';
import 'package:orion/features/sessions/presentation/session_scores_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:orion/widgets/rl_score_bar.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// A phone-sized view, tall enough that a lazy list builds everything.
void _tall(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Widget host({ScriptedHttpService? http, Widget? home}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        // sessionSummaryFetchProvider fires on every open where the store
        // doesn't already have a summary — a "still computing" response
        // keeps that a no-op rather than an error for every test that isn't
        // specifically about a scored session (which never issues the
        // request at all, since the store already has one).
        httpServiceProvider.overrideWithValue(
          http ??
              ScriptedHttpService(
                <Object?>[summaryComputingJson()],
                // The summary screen asks for the time-loss ranking as well as
                // its own summary. Registered by route rather than queued, so
                // no test depends on which provider resolves first.
                routes: <String, Object?>{
                  '/opportunities': emptyOpportunitiesJson(),
                },
              ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: home ?? SessionSummaryScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('a scored session shows four scores on the score screen', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    // Everything reads on the wire's own 0-10 scale: the overall in the ring,
    // then the four sub-scores in the order the design lists them.
    expect(find.text('7.6'), findsOneWidget);
    expect(find.text('6.4'), findsOneWidget); // Pace
    expect(find.text('7.9'), findsOneWidget); // Consistency
    expect(find.text('7.1'), findsOneWidget); // Control
    expect(find.text('5.9'), findsOneWidget); // Improvement
    expect(find.text('Pace'), findsOneWidget);
    expect(find.text('Consistency'), findsOneWidget);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Improvement'), findsOneWidget);
  });

  testWidgets('a scored session leads with its best lap and six figures', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // The heading's best lap, then the six flat figures.
    expect(find.text('1:28.412'), findsOneWidget);
    expect(find.text('best lap'), findsOneWidget);
    expect(find.text('12:01.840'), findsOneWidget); // total time
    expect(find.text('118 mph'), findsOneWidget); // top speed
    expect(find.text('Avg speed'), findsOneWidget);
    expect(find.text('Max G'), findsOneWidget);

    // The way in to everything else.
    expect(find.text('Driver score'), findsOneWidget);
    expect(find.text('Lap times'), findsOneWidget);
    expect(find.text('Coaching'), findsOneWidget);
  });

  testWidgets('the rows open the score, lap and coaching screens', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Driver score'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionScoresScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lap times').first);
    await tester.pumpAndSettle();
    expect(find.byType(LapTimesScreen), findsOneWidget);
  });

  testWidgets('the info icon opens the score breakdown sheet', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    // The action button sits on the top row, ahead of the back button.
    await tester.tap(find.byType(RlIconButton).first);
    await tester.pumpAndSettle();

    expect(find.text('How scores are calculated'), findsOneWidget);
    // One section per sub-score, each with its own copy. Overall isn't
    // one of them: it's a weighting of the other four, not its own thing
    // to explain.
    expect(find.text('Pace'), findsWidgets);
    expect(
      find.textContaining('compared to your own best clean lap'),
      findsOneWidget,
    );
  });

  testWidgets(
    'a null score draws its bar unavailable and still names its reason',
    (WidgetTester tester) async {
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            scoreReasons: <String, String>{
              'score_improvement': 'insufficient_laps',
              'score_pace': 'no_reference',
            },
            overrides: <String, Object?>{
              'score_improvement': null,
              'score_pace': null,
            },
          ),
        ),
      );

      await tester.pumpWidget(
        host(home: SessionScoresScreen(sessionId: sessionId)),
      );
      await tester.pumpAndSettle();

      // A null score draws its bar unavailable — no number, the reason in
      // its place — rather than the ring-and-zero simplification.
      expect(find.text('No personal best here yet'), findsOneWidget);
      // Improvement needs four clean laps; the copy names its own threshold
      // rather than quoting Consistency's three.
      expect(find.text('Needs at least 4 clean laps'), findsOneWidget);

      // The two present scores still read; the two missing ones show a dash.
      expect(find.text('—'), findsNWidgets(2));
    },
  );

  testWidgets('a reason this build does not recognise still reads as one', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(
          scoreReasons: <String, String>{'score_control': 'sensor_on_fire'},
          overrides: <String, Object?>{'score_control': null},
        ),
      ),
    );

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    // The server explained itself in a word this build predates. That is
    // still an explanation, and a bare dash would throw it away.
    expect(find.text('Not enough data for this one'), findsOneWidget);
  });

  testWidgets('a withheld overall renders the sub-scores plus the reason', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(lowConfidenceSummaryJson()),
    );

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    // Not an error state: a confidence floor withheld the headline, and the
    // four sub-scores underneath it are real.
    expect(
      find.text('Recording quality too low for an overall score'),
      findsOneWidget,
    );
    // The ring shows a dash, but the four sub-scores are unaffected.
    expect(find.text('—'), findsOneWidget);
    expect(find.text('6.4'), findsOneWidget);
    expect(find.text('5.9'), findsOneWidget);
    expect(find.text('6.4'), findsOneWidget);
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('theoretical best and actual best appear together', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('You had a 1:26.940 in you'), findsOneWidget);
    expect(find.textContaining('You drove 1:28.412'), findsOneWidget);
    expect(find.textContaining('1.47s away'), findsOneWidget);
  });

  testWidgets('no theoretical best means no card, not an invented one', (
    WidgetTester tester,
  ) async {
    // The common case: a layout with no split lines and no corners.
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(
          overrides: <String, Object?>{
            'theoretical_best_ms': null,
            'segment_count': null,
            'segment_source': null,
          },
        ),
      ),
    );

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('in you'), findsNothing);
    // The scores still render — they never depended on geometry.
    expect(find.text('7.6'), findsOneWidget);
    expect(find.text('Pace'), findsOneWidget);
  });

  testWidgets('a free drive gets its own card, not a scorecard with blanks', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(freeDriveSummaryJson()),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Free drive'), findsOneWidget);
    // Distance, duration, top speed, peak G — and Control on its own. Four
    // score slots with three empty is exactly what `no_laps` exists to avoid.
    expect(find.byType(RlScoreBar), findsOneWidget);
    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('Peak G'), findsOneWidget);
    expect(find.text('Not applicable to a free drive'), findsNothing);
  });

  testWidgets('an empty opportunities list reads as a property of the track', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(home: SessionScoresScreen(sessionId: sessionId)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('no split lines or corners recorded'),
      findsOneWidget,
    );
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('the top opportunities appear with the laps backing them', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(
        home: SessionScoresScreen(sessionId: sessionId),
        http: ScriptedHttpService(
          <Object?>[],
          routes: <String, Object?>{'/opportunities': opportunitiesJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Segment indices are zero-based on the wire; a driver counts from one.
    expect(find.text('Segment 5'), findsOneWidget);
    expect(find.text('0.42s available'), findsOneWidget);
    // A ranking built on nine laps says so — one built on two deserves less
    // trust, and hiding the count would make them look alike.
    expect(find.textContaining('over 9 clean laps'), findsWidgets);
  });

  testWidgets('an unscored session shows the scoring-in-progress state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
    expect(find.byType(RlScoreBar), findsNothing);
  });

  testWidgets('an untimed session says it will never be scored', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        configName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // "Check back shortly" would be a wait that never ends: nothing scores a
    // free drive, so the empty state has to say so rather than imply a delay.
    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.text('No lap scoring'), findsOneWidget);
    expect(find.textContaining('free drive isn\'t timed'), findsOneWidget);
  });

  testWidgets('a long track name wraps instead of shrinking or clipping', (
    WidgetTester tester,
  ) async {
    const String name = 'Thunderhill Raceway Park East Bypass Clockwise';
    store = FakeSessionStore(<StoredSession>[
      storedSession(id: sessionId, trackName: name),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final Finder title = find.text(name);
    final Text text = tester.widget(title);
    expect(text.maxLines, isNull);
    expect(
      find.ancestor(of: title, matching: find.byType(FittedBox)),
      findsNothing,
    );
    // Taller than one line of the title style, so it really did wrap; and the
    // menu stays level with the first line rather than the middle.
    final double lineHeight = text.style!.fontSize! * text.style!.height!;
    expect(tester.getSize(title).height, greaterThan(lineHeight * 1.5));
    expect(
      tester.getTopLeft(find.bySemanticsLabel('More options')).dy,
      lessThanOrEqualTo(tester.getTopLeft(title).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the fastest lap is green and the slowest is red', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2', durationMs: 95000, quality: 'clean'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('1:28.412')).palette;
    // Green, not the purple the mini-sector strip uses: this row is the time
    // to beat, not a delta against one.
    expect(
      tester.widget<Text>(find.text('1:28.412')).style?.color,
      palette.success,
    );
    expect(
      tester.widget<Text>(find.text('1:28.412')).style?.color,
      isNot(palette.best),
    );
    // The slow lap is flagged on its gap, which is past the 1.5% line.
    expect(
      tester.widget<Text>(find.text('+6.588')).style?.color,
      palette.danger,
    );
  });

  testWidgets('the optimal lap row appears once two laps have cached samples', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 90000, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000, quality: 'clean'),
      ),
    ]);
    for (final int lap in <int>[1, 2]) {
      await store.upsertSamples(sessionId, lap, <ApiTelemetrySample>[
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: lap),
        ),
        ApiTelemetrySample.fromJson(
          sampleJson(elapsedS: 90, lat: 39.24, lng: -77.96, lapNumber: lap),
        ),
      ]);
    }

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Optimal lap'), findsOneWidget);
  });

  testWidgets(
    'the optimal lap row is absent with fewer than two sampled laps',
    (WidgetTester tester) async {
      await store.upsertLaps(sessionId, <ApiLap>[
        ApiLap.fromJson(
          lapJson(
            lapNumber: 1,
            id: 'lap-1',
            durationMs: 90000,
            quality: 'clean',
          ),
        ),
      ]);

      await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
      await tester.pumpAndSettle();

      expect(find.text('Optimal lap'), findsNothing);
    },
  );

  testWidgets('tapping a closed lap pushes lap playback', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsOneWidget);
  });

  testWidgets('an unclosed lap is shown but is not tappable', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', quality: 'clean'),
      ), // no duration
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
  });

  testWidgets('a non-clean lap is set apart and explains itself on tap', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(
          lapNumber: 2,
          id: 'lap-2',
          durationMs: 99000,
          quality: 'traffic',
          qualityReason: 'segment 3 was 4.1s slower than the median',
        ),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Traffic'), findsOneWidget);

    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('lost to something other than'), findsOneWidget);
    // The server's own sentence is English and unlocalized, so it supports the
    // translated copy rather than standing in for it.
    expect(
      find.text('segment 3 was 4.1s slower than the median'),
      findsOneWidget,
    );
  });

  testWidgets('an unjudged lap does not read as clean', (
    WidgetTester tester,
  ) async {
    // A session recorded before the classifier existed: Perseus omits the
    // column entirely, and "not yet judged" must not launder into "good".
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Unjudged'), findsOneWidget);

    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining("hasn't been judged"), findsOneWidget);
  });
}
