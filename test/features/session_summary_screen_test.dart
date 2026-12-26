import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/drive_replay_screen.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/lap_times_screen.dart';
import 'package:orion/features/sessions/presentation/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_route_mark.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_gap_chart.dart';
import 'package:orion/features/sessions/presentation/widgets/score_summary_card.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_score_bar.dart';

import '../support/fake_session_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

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

  testWidgets(
    'a scored session shows the overall and four scores on the summary',
    (WidgetTester tester) async {
      await store.upsertSummary(sessionId, summary());

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      // Everything reads as whole numbers: the overall figure, then the four sub-scores in the order the design lists them.
      expect(find.text('76'), findsOneWidget);
      expect(find.text('64'), findsOneWidget); // Pace
      expect(find.text('79'), findsOneWidget); // Consistency
      expect(find.text('71'), findsOneWidget); // Control
      expect(find.text('59'), findsOneWidget); // Improvement
      expect(find.text('Pace'), findsOneWidget);
      expect(find.text('Consistency'), findsOneWidget);
      expect(find.text('Control'), findsOneWidget);
      expect(find.text('Improvement'), findsOneWidget);
    },
  );

  testWidgets('a low-confidence score is dimmed and says so', (
    WidgetTester tester,
  ) async {
    Future<Color?> overallColor(double confidence) async {
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            overrides: <String, Object?>{'score_confidence': confidence},
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      return tester.widget<Text>(find.text('76')).style?.color;
    }

    // Five clean laps on a good recording, then four.
    final Color? confident = await overallColor(0.79);
    expect(find.text('Low confidence'), findsNothing);

    final Color? thin = await overallColor(0.69);
    expect(find.text('Low confidence'), findsOneWidget);
    expect(thin, isNot(confident));

    // The same goes for a score's own page.
    await tester.ensureVisible(find.text('Pace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pace'));
    await tester.pumpAndSettle();
    expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
    expect(find.text('Low confidence'), findsOneWidget);
  });

  testWidgets('a scored session leads with its best lap and six figures', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // The best-lap card, then the six flat figures.
    expect(find.text('1:28.412'), findsOneWidget);
    expect(find.textContaining('Best lap'), findsOneWidget);
    expect(find.text('12:01.840'), findsOneWidget); // total time
    expect(find.text('118 mph'), findsOneWidget); // top speed
    // The server's figure, not total distance over clean-lap time (75 mph).
    expect(find.text('68 mph'), findsOneWidget);
    expect(find.text('Avg speed'), findsOneWidget);
    expect(find.text('1.1 / 0.9g'), findsOneWidget);
    expect(find.text('Max G · lat / long'), findsOneWidget);

    // The score card, then the lap chart, all on the one page.
    expect(find.text('Driver score'), findsOneWidget);
    expect(find.text('Pace'), findsOneWidget);
    expect(find.text('Improvement'), findsOneWidget);

    // 7.6 shows as 76 in the ring. Scores carry no band words, only numbers.
    expect(find.text('76'), findsOneWidget);
    expect(find.text('GOOD'), findsNothing);
    expect(find.text('Fair'), findsNothing);
    expect(find.text('Good'), findsNothing);
  });

  testWidgets('Max G is a dash, not the gravity figure, when unaligned', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson()
          ..remove('max_lat_g')
          ..remove('max_long_g'),
      ),
    );

    final ScriptedHttpService http = ScriptedHttpService(
      <Object?>[summaryComputingJson()],
      routes: <String, Object?>{'/opportunities': emptyOpportunitiesJson()},
    );
    await tester.pumpWidget(host(http: http));
    await tester.pumpAndSettle();

    // A second request for this figure is what made the tile change on screen.
    expect(http.paths.where((String p) => p.endsWith('/gg')), isEmpty);
    expect(find.text('Max G · lat / long'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('1.3g'), findsNothing);
  });

  testWidgets(
    'the score card opens a sub-score row, and the figure goes nowhere',
    (WidgetTester tester) async {
      await store.upsertSummary(sessionId, summary());

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Driver score'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Driver score'));
      await tester.pumpAndSettle();
      expect(find.byType(ScoreDrilldownScreen), findsNothing);
      expect(find.byType(SessionSummaryScreen), findsOneWidget);

      await tester.ensureVisible(find.text('Pace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pace'));
      await tester.pumpAndSettle();
      expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
    },
  );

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

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      // A null score draws its bar unavailable — no number, the reason in
      // its place — rather than the ring-and-zero simplification.
      expect(find.text('No personal best here yet'), findsOneWidget);
      // Improvement needs four clean laps; the copy names its own threshold
      // rather than quoting Consistency's three.
      expect(find.text('Not enough clean laps'), findsOneWidget);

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

    await tester.pumpWidget(host());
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Not an error state: a confidence floor withheld the headline, and the
    // four sub-scores underneath it are real.
    expect(find.text('Not enough data for an overall score'), findsOneWidget);
    // The headline gives its reason, but the four sub-scores are unaffected.
    expect(find.text('—'), findsNothing);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('59'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('a free drive gets its own card, not a scorecard with blanks', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(freeDriveSummaryJson()),
    );

    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          const <Object?>[],
          routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The header names the drive; "Unknown track" would read as a sync fault.
    expect(find.text('Free drive'), findsOneWidget);
    expect(find.text('Unknown track'), findsNothing);
    // The route, drawn from the trace, stands in for a layout outline.
    expect(find.byType(DriveRouteMark), findsOneWidget);
    // Distance leads; duration, average moving and top speed follow. No
    // scorecard: a free drive is never scored.
    expect(find.text('driven'), findsOneWidget);
    expect(find.text('Avg moving'), findsOneWidget);
    expect(find.byType(ScoreSummaryCard), findsNothing);
    // The server's first-to-last-sample duration, not end minus start, to
    // the second: milliseconds are noise on a half-hour drive.
    expect(find.text('29:06'), findsOneWidget);
    // No score row: a drive with no laps is not graded.
    expect(find.text('Control'), findsNothing);
    expect(find.text('68'), findsNothing);
    expect(find.text('Replay drive'), findsOneWidget);
    expect(find.text('Not applicable to a free drive'), findsNothing);
    expect(find.textContaining('no driver score'), findsNothing);
  });

  testWidgets('a free drive opens its replay', (WidgetTester tester) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackName: null,
        sessionType: SessionType.freeDrive,
      ),
    ]);
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(freeDriveSummaryJson()),
    );

    await tester.pumpWidget(
      host(
        http: ScriptedHttpService(
          const <Object?>[],
          routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Replay drive'));
    await tester.tap(find.text('Replay drive'));
    await tester.pumpAndSettle();

    expect(find.byType(DriveReplayScreen), findsOneWidget);
  });

  testWidgets('an unscored session shows the scoring-in-progress state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
    expect(find.byType(RlScoreBar), findsNothing);
  });

  testWidgets('a session the server gave up on stops saying to check back', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        summaryStatus: SummaryStatus.failed,
        summaryAttempts: SummaryStatus.maxAttempts,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.text('Scoring didn\'t finish'), findsOneWidget);
  });

  testWidgets('a failure with attempts left is still worth waiting for', (
    WidgetTester tester,
  ) async {
    store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        summaryStatus: SummaryStatus.failed,
        summaryAttempts: 1,
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Scoring in progress'), findsOneWidget);
  });

  testWidgets('an untimed session says nothing about scoring', (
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

    // Nothing scores a free drive, so the page neither implies a delay nor
    // explains the absence.
    expect(find.text('Scoring in progress'), findsNothing);
    expect(find.byType(RlEmptyState), findsNothing);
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

  testWidgets('back and the menu stay put and work once scrolled', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final Finder back = find.bySemanticsLabel('Back');
    final Finder more = find.bySemanticsLabel('More options');
    final Offset backAt = tester.getCenter(back);
    final Offset moreAt = tester.getCenter(more);
    final double paceAt = tester.getTopLeft(find.text('Pace')).dy;

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Pace')).dy, lessThan(paceAt));
    expect(tester.getCenter(back), backAt);
    expect(tester.getCenter(more), moreAt);

    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('Export data'), findsOneWidget);
  });

  testWidgets('the lap chart gives the fastest lap the longest bar', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 0, id: 'lap-0', durationMs: 120000, quality: 'out'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000, quality: 'clean'),
      ),
    ]);

    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    double barWidth(String time) {
      final Finder row = find.ancestor(
        of: find.text(time),
        matching: find.byType(Row),
      );
      return tester
          .getSize(
            find
                .descendant(of: row.first, matching: find.byType(DecoratedBox))
                .first,
          )
          .width;
    }

    final Finder chart = find.byType(LapGapChart);
    expect(
      find.descendant(of: chart, matching: find.text('Best')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: chart, matching: find.text('+1.588')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: chart, matching: find.text('Out lap')),
      findsOneWidget,
    );
    expect(barWidth('1:28.412'), greaterThan(barWidth('1:30.000')));
    expect(barWidth('1:30.000'), greaterThan(barWidth('2:00.000')));
  });

  testWidgets('the lap chart starts at lap 1 and stops after ten', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      for (int n = 0; n <= 20; n++)
        ApiLap.fromJson(
          lapJson(
            lapNumber: n,
            id: 'lap-$n',
            // The last lap is a cool-down that must not flatten the bars.
            durationMs: n == 20 ? 177720 : 88000 + n * 100,
            quality: n == 0 ? 'out' : 'clean',
          ),
        ),
    ]);
    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    Finder inChart(String text) => find.descendant(
      of: find.byType(LapGapChart),
      matching: find.text(text),
    );
    expect(inChart('0'), findsOneWidget);
    expect(inChart('1'), findsOneWidget);
    expect(inChart('10'), findsOneWidget);
    expect(inChart('11'), findsNothing);
    expect(inChart('20'), findsNothing);

    double share(String time) => tester
        .widget<FractionallySizedBox>(
          find.descendant(
            of: find
                .ancestor(of: inChart(time), matching: find.byType(Row))
                .first,
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .widthFactor!;
    expect(share('1:28.100'), 1);
    expect(share('1:29.000'), closeTo(0.28, 0.001));
  });

  testWidgets('a long lap time or number stays on one line in the lap chart', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(
          lapNumber: 100,
          id: 'lap-100',
          durationMs: 720985,
          quality: 'clean',
        ),
      ),
    ]);

    await store.upsertSummary(sessionId, summary());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final Finder chart = find.byType(LapGapChart);
    for (final String text in <String>['12:00.985', '100']) {
      final Finder label = find.descendant(
        of: chart,
        matching: find.text(text),
      );
      expect(tester.getSize(label).height, lessThan(20), reason: text);
    }
  });

  testWidgets('a zero-time last lap is neither best nor a reference', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'l1', durationMs: 122300, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'l2', durationMs: 121800, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 3, id: 'l3', durationMs: 142800, quality: 'in'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 4, id: 'l4', durationMs: 0, quality: 'in'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('2:01.800')).palette;
    expect(
      tester.widget<Text>(find.text('2:01.800')).style?.color,
      palette.success,
    );
    expect(find.text('+0.500'), findsOneWidget);
    expect(find.text('0.000'), findsNothing);
  });

  testWidgets('the fastest lap is green and the slowest is red', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2', durationMs: 95000, quality: 'clean'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    final AppPalette palette = tester
        .element(find.text('1:28.412').last)
        .palette;
    // Green, not the purple the mini-sector strip uses: this row is the time
    // to beat, not a delta against one.
    expect(
      tester.widget<Text>(find.text('1:28.412').last).style?.color,
      palette.success,
    );
    expect(
      tester.widget<Text>(find.text('1:28.412').last).style?.color,
      isNot(palette.best),
    );
    // The slow lap is flagged on its gap, which is past the 1.5% line.
    expect(
      tester.widget<Text>(find.text('+6.588').last).style?.color,
      palette.danger,
    );
  });

  testWidgets('the optimal lap is on the summary, not in the lap times table', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(
          overrides: <String, Object?>{
            'best_lap_ms': 88412,
            'theoretical_best_ms': 87100,
          },
        ),
      ),
    );
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2', durationMs: 90000, quality: 'clean'),
      ),
      // An unclosed in-lap must never feed the figure.
      ApiLap.fromJson(lapJson(lapNumber: 3, id: 'lap-3', quality: 'in')),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();
    expect(find.text('Optimal lap'), findsNothing);
    expect(find.text('1:27.100'), findsNothing);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Optimal lap'));
    expect(find.text('1:27.100'), findsOneWidget);
  });

  testWidgets('out, in and best laps show a muted dash, never a red gap', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 0, id: 'l0', durationMs: 243030, quality: 'out'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'l1', durationMs: 144253, quality: 'clean'),
      ),
      ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'l2', durationMs: 282283, quality: 'in'),
      ),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('+138.030'), findsNothing);
    final Finder dashes = find.text('\u2014');
    expect(dashes, findsNWidgets(3));
    final AppPalette palette = tester.element(dashes.first).palette;
    for (final Text dash in tester.widgetList<Text>(dashes)) {
      expect(dash.style?.color, palette.inkMuted);
    }
  });

  testWidgets('the best lap card shows a dash when there is no optimal lap', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(overrides: <String, Object?>{'theoretical_best_ms': null}),
      ),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Optimal lap'), findsOneWidget);
    expect(find.text('\u2014'), findsWidgets);
  });

  testWidgets('tapping a closed lap pushes lap playback', (
    WidgetTester tester,
  ) async {
    await store.seedLaps(sessionId, <ApiLap>[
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
    await store.seedLaps(sessionId, <ApiLap>[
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
    await store.seedLaps(sessionId, <ApiLap>[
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

    expect(
      find.text('Slowed by something other than your driving.'),
      findsOneWidget,
    );
  });

  testWidgets('an unjudged lap does not read as clean', (
    WidgetTester tester,
  ) async {
    // A session recorded before the classifier existed: Perseus omits the
    // column entirely, and "not yet judged" must not launder into "good".
    await store.seedLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412)),
    ]);

    await tester.pumpWidget(host(home: LapTimesScreen(sessionId: sessionId)));
    await tester.pumpAndSettle();

    expect(find.text('Unjudged'), findsOneWidget);

    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining('Not judged yet'), findsOneWidget);
  });
}
