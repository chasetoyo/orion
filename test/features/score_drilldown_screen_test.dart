import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/score_notes.dart';
import 'package:orion/features/sessions/presentation/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/features/sessions/presentation/widgets/score_dot_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  const StoredSessionSummary summary = StoredSessionSummary(
    isDetailed: true,
    bestLapMs: 88_412,
    topAccelG: 1.32,
    peakG: 1.18,
    scorePace: 6.4,
    scoreConsistency: 7.9,
    scoreControl: 7.0,
    controlGripScore: 6.2,
    controlSmoothScore: 8.2,
    scoreOverall: 7.6,
    // Improvement withheld, with the scorer's reason.
    scoreReasons: ScoreReasons(<String, String>{
      'score_improvement': 'insufficient_laps',
    }),
    paceReferenceMs: 87_900,
    segmentCount: 3,
  );

  // Lap 0 is the out lap and lap 6 never closed: neither may be charted.
  const List<int?> durations = <int?>[
    120_000,
    90_100,
    89_300,
    93_900,
    88_412,
    89_700,
    null,
  ];

  Future<FakeSessionStore> seededStore({
    StoredSessionSummary current = summary,
    List<StoredSession> others = const <StoredSession>[],
  }) async {
    final FakeSessionStore store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackConfigId: trackConfigId,
        startedAt: DateTime.utc(2026, 7, 20, 14),
        summary: current,
      ),
      ...others,
    ]);
    await store.seedLaps(sessionId, <ApiLap>[
      for (int i = 0; i < durations.length; i++)
        ApiLap(
          id: 'lap-$i',
          sessionId: sessionId,
          lapNumber: i,
          quality: i == 0
              ? LapQuality.out
              : durations[i] == null
              ? LapQuality.unclassified
              : LapQuality.clean,
          durationMs: durations[i],
        ),
    ]);
    return store;
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Map<String, Object?> routes = const <String, Object?>{},
    StoredSessionSummary current = summary,
    List<StoredSession> others = const <StoredSession>[],
  }) async {
    final FakeSessionStore store = await seededStore(
      current: current,
      others: others,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(<Object?>[], routes: routes),
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pace charts best laps by session against the reference', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.pace,
      ),
      routes: <String, Object?>{'/me/progress': progressJson()},
    );

    expect(find.text('Pace'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('Best lap is 0.6% off your previous best.'), findsOne);
    expect(find.text('Best lap by session'), findsOneWidget);
    // Opens on this session's own dot, wherever it falls in the run.
    final ScoreDotChart chart = tester.widget(find.byType(ScoreDotChart));
    expect(chart.initialIndex, 1);
    expect(chart.referenceMs, 87_900);

    await tester.scrollUntilVisible(find.text('Previous best'), 200);
    // Both signed against the all-time best, which is this session's lap.
    expect(find.text('−0.51s'), findsOneWidget);
    expect(find.text('All-time best'), findsWidgets);
  });

  testWidgets('consistency leaves out the out lap and the unclosed lap', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.consistency,
      ),
      routes: <String, Object?>{'/segments': segmentsJson()},
    );

    final ScoreDotChart chart = tester.widget(find.byType(ScoreDotChart));
    expect(chart.points, hasLength(5));
    expect(chart.bandMs, isNotNull);
    expect(chart.startLabel, '1');
    expect(chart.endLabel, '5');
    // The segments fixture covers laps 3 and 7 only, too few of the racing
    // laps to rank a sector honestly.
    await tester.scrollUntilVisible(find.text('Least consistent'), 200);
    expect(
      find.textContaining('Needs a few clean laps with sector times'),
      findsOneWidget,
    );
  });

  testWidgets('a withheld score explains itself and draws no chart', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.improvement,
      ),
    );

    expect(find.text('Not enough clean laps'), findsOneWidget);
    expect(find.byType(ScoreDotChart), findsNothing);
    expect(find.textContaining('Whether you got faster'), findsOneWidget);
  });

  // The fixture's laps fit a line 0.17s faster each lap.
  for (final (double value, String? note, bool drawsTrend)
      in <(double, String?, bool)>[
        (7.0, '0.17s faster each lap · 0.7% faster by the end', true),
        // Shown as 50: the server found nothing beyond ordinary variation.
        (5.04, 'No clear trend from lap to lap', false),
        // The server's fit went the other way, so ours is not quoted.
        (3.0, null, false),
      ]) {
    testWidgets('an improvement of $value only quotes a trend it agrees with', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        const ScoreDrilldownScreen(
          sessionId: sessionId,
          score: SessionScore.improvement,
        ),
        current: StoredSessionSummary(
          isDetailed: true,
          bestLapMs: 88_412,
          scoreImprovement: value,
        ),
      );

      expect(
        tester.widget<ScoreDotChart>(find.byType(ScoreDotChart)).trend,
        drawsTrend ? isNotNull : isNull,
      );
      if (note != null) expect(find.text(note), findsOneWidget);
      if (!drawsTrend) expect(find.textContaining('each lap'), findsNothing);
    });
  }

  testWidgets('control reads out the direction that is tapped', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.control,
      ),
      routes: <String, Object?>{'/analysis/gg': ggJson()},
    );

    // The key reads as a caption: under the wheel, never before it.
    expect(
      tester.getTopLeft(find.text('Longer wedge, more grip used')).dy,
      greaterThan(
        tester
            .getBottomLeft(
              find.descendant(
                of: find.byType(GgPlot),
                matching: find.byType(AspectRatio),
              ),
            )
            .dy,
      ),
    );
    // The same figure the Grip screen shows, never the one with gravity in it.
    expect(find.text('Peak 1.18g'), findsOneWidget);
    expect(find.textContaining('1.32g'), findsNothing);

    final Finder circle = find.descendant(
      of: find.byType(GgPlot),
      matching: find.byType(AspectRatio),
    );
    await tester.ensureVisible(circle);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(circle) + const Offset(40, 0));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Close to your peak.'), 100);
    expect(find.text('Right'), findsOneWidget);
    expect(find.text('1.02g'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('How much of your car'),
      100,
    );
    // The halves sit between the wheel and the footer, each explained.
    final List<double> tops = <double>[
      tester.getBottomLeft(find.byType(GgPlot)).dy,
      for (final Finder text in <Finder>[
        find.text('Grip used'),
        find.textContaining('How close your weaker directions'),
        find.text('Smoothness'),
        find.textContaining('How gradually you braked'),
        find.textContaining('How much of your car'),
      ])
        tester.getTopLeft(text).dy,
    ];
    expect(tops, orderedEquals(<double>[...tops]..sort()));
    expect(find.text('62'), findsOneWidget);
    expect(find.text('82'), findsOneWidget);
  });

  testWidgets('an unaligned session still reads out taps, without directions', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.control,
      ),
      routes: <String, Object?>{'/analysis/gg': ggJson(aligned: false)},
    );

    final Finder circle = find.descendant(
      of: find.byType(GgPlot),
      matching: find.byType(AspectRatio),
    );
    await tester.ensureVisible(circle);
    await tester.pumpAndSettle();
    // Down and left, the fixture's short wedge.
    await tester.tapAt(tester.getCenter(circle) + const Offset(-30, 30));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('0.42g'), 100);
    expect(find.textContaining("couldn't tell"), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Braking( \+|$)')), findsNothing);
    expect(find.text('Your least used grip.'), findsNothing);
  });

  testWidgets('execution ranks the sectors on one zero-based scale', (
    WidgetTester tester,
  ) async {
    // Lap 4 is the best racing lap: 0.40s, 0.10s and nothing lost.
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.execution,
      ),
      routes: <String, Object?>{
        '/opportunities': <String, Object?>{
          'session_id': sessionId,
          'clean_lap_count': 5,
          'segment_source': 'split_lines',
          'opportunities': <Map<String, Object?>>[
            for (final (int index, int best) in <(int, int)>[
              (0, 29_412),
              (1, 28_900),
              (2, 29_600),
            ])
              <String, Object?>{
                'segment_index': index,
                'best_ms': best,
                'best_lap_number': 3,
              },
          ],
        },
        '/segments': <String, Object?>{
          'session_id': sessionId,
          'segments': <Map<String, Object?>>[
            for (final (int index, int ms) in <(int, int)>[
              (0, 29_412),
              (1, 29_000),
              (2, 30_000),
            ])
              <String, Object?>{
                'lap_number': 4,
                'segment_index': index,
                'duration_ms': ms,
              },
          ],
        },
      },
      current: const StoredSessionSummary(
        isDetailed: true,
        bestLapMs: 88_412,
        theoreticalBestMs: 87_912,
        scoreExecution: 8.6,
      ),
    );
    await tester.scrollUntilVisible(find.text('No time lost'), 200);

    final List<double> tops = <double>[
      for (final String sector in <String>['Sector 3', 'Sector 2', 'Sector 1'])
        tester.getTopLeft(find.text(sector)).dy,
    ];
    expect(tops, orderedEquals(<double>[...tops]..sort()));

    final List<double> factors = <double>[
      for (final FractionallySizedBox bar
          in tester.widgetList<FractionallySizedBox>(
            find.descendant(
              of: find.byType(Table),
              matching: find.byType(FractionallySizedBox),
            ),
          ))
        bar.widthFactor!,
    ];
    expect(factors, <double>[1, 0.25, 0]);
    expect(
      tester.getTopRight(find.text('+0.40s')).dx,
      tester.getTopRight(find.text('No time lost')).dx,
    );
    expect(find.textContaining('clean laps'), findsNothing);
  });

  testWidgets('a perfect execution shows the same figures as any other', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.execution,
      ),
      routes: <String, Object?>{
        // Nothing to gain anywhere, so the server ranks nothing.
        '/opportunities': emptyOpportunitiesJson(),
        '/segments': <String, Object?>{
          'session_id': sessionId,
          'segments': <Map<String, Object?>>[
            for (final (int index, int ms) in <(int, int)>[
              (0, 29_412),
              (1, 59_000),
            ])
              <String, Object?>{
                'lap_number': 4,
                'segment_index': index,
                'duration_ms': ms,
              },
          ],
        },
      },
      current: const StoredSessionSummary(
        isDetailed: true,
        bestLapMs: 88_412,
        theoreticalBestMs: 88_412,
        scoreExecution: 10,
      ),
    );

    expect(
      find.text('Your best lap already matches your best sectors.'),
      findsOneWidget,
    );
    expect(find.text('Best clean lap'), findsOneWidget);
    expect(find.text('Best sectors combined'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sector 2'), 200);
    expect(find.text('No time lost'), findsNWidgets(2));
  });

  testWidgets('each row of the score card opens its drilldown', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const SessionSummaryScreen(sessionId: sessionId),
      routes: <String, Object?>{
        '/opportunities': emptyOpportunitiesJson(),
        '/segments': segmentsJson(),
      },
    );

    await tester.ensureVisible(find.text('Consistency'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consistency'));
    await tester.pumpAndSettle();

    expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
    expect(find.text('Lap times'), findsOneWidget);
  });

  testWidgets('a session scored before the halves existed has no smoothness', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const ScoreDrilldownScreen(
        sessionId: sessionId,
        score: SessionScore.control,
      ),
      routes: <String, Object?>{'/analysis/gg': ggJson()},
      current: const StoredSessionSummary(
        isDetailed: true,
        topAccelG: 1.32,
        peakG: 1.18,
        scoreControl: 7.0,
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Smoothness'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('Peak 1.18g'), findsOneWidget);
  });

  for (final (double ggPeak, Matcher legend) in <(double, Matcher)>[
    (1.18, findsOneWidget),
    (0, findsNothing),
  ]) {
    testWidgets('a summary without peak_g has no caption, g-g peak $ggPeak', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        const ScoreDrilldownScreen(
          sessionId: sessionId,
          score: SessionScore.control,
        ),
        routes: <String, Object?>{
          '/analysis/gg': ggJson()..['peak_g'] = ggPeak,
        },
        current: const StoredSessionSummary(
          isDetailed: true,
          topAccelG: 1.32,
          scoreControl: 7.0,
          controlGripScore: 6.2,
          controlSmoothScore: 8.2,
        ),
      );

      // The legend alone can borrow the g-g figure, and only a real one.
      expect(find.byType(GgPlot), findsOneWidget);
      expect(find.textContaining('Peak'), legend);
      expect(find.textContaining('1.32g'), findsNothing);
    });
  }

  test('signed seconds keep a true minus and the sign on a tie', () {
    expect(ScoreNotes.signedSeconds(-960), '−0.96');
    expect(ScoreNotes.signedSeconds(350), '+0.35');
    expect(ScoreNotes.signedSeconds(0), '+0.00');
  });
}
