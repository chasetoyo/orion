import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/score_notes.dart';
import 'package:orion/features/sessions/presentation/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_scores_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/features/sessions/presentation/widgets/score_dot_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  const StoredSessionSummary summary = StoredSessionSummary(
    isDetailed: true,
    bestLapMs: 88_412,
    topAccelG: 1.32,
    scorePace: 6.4,
    scoreConsistency: 7.9,
    scoreControl: 7.0,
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

  Future<FakeSessionStore> seededStore() async {
    final FakeSessionStore store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackConfigId: trackConfigId,
        summary: summary,
      ),
    ]);
    await store.upsertLaps(sessionId, <ApiLap>[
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
  }) async {
    final FakeSessionStore store = await seededStore();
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
    expect(find.text('6.4'), findsOneWidget);
    expect(find.text('Best lap is 0.6% off the track reference.'), findsOne);
    expect(find.text('Best lap by session'), findsOneWidget);
    // Opens on this session's own dot, wherever it falls in the run.
    final ScoreDotChart chart = tester.widget(find.byType(ScoreDotChart));
    expect(chart.initialIndex, 1);
    expect(chart.referenceMs, 87_900);

    await tester.scrollUntilVisible(find.text('Track reference'), 200);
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

    expect(find.text('Needs at least 4 clean laps'), findsOneWidget);
    expect(find.byType(ScoreDotChart), findsNothing);
    expect(find.textContaining('Whether you got faster'), findsOneWidget);
  });

  testWidgets('control splits the score into grip and smoothness', (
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

    expect(find.byType(GgPlot), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Smoothness'), 200);
    // 10 × 0.62 roundness, and the remainder of 7.0 at the 0.4 weight.
    expect(find.text('6.2'), findsOneWidget);
    expect(find.text('8.2'), findsOneWidget);
  });

  testWidgets('each row of the driver score opens its drilldown', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      const SessionScoresScreen(sessionId: sessionId),
      routes: <String, Object?>{
        '/opportunities': emptyOpportunitiesJson(),
        '/segments': segmentsJson(),
      },
    );

    await tester.tap(find.text('Consistency'));
    await tester.pumpAndSettle();

    expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
    expect(find.text('Lap times'), findsOneWidget);
  });

  test('signed seconds keep a true minus and the sign on a tie', () {
    expect(ScoreNotes.signedSeconds(-960), '−0.96');
    expect(ScoreNotes.signedSeconds(350), '+0.35');
    expect(ScoreNotes.signedSeconds(0), '+0.00');
  });

  test('the control breakdown recombines to the score it splits', () {
    final ControlBreakdown parts = ControlBreakdown.of(
      control: 5.7,
      roundness: 0.28,
    )!;
    expect(parts.usingTheCar, closeTo(2.8, 1e-9));
    expect(parts.smoothness, closeTo(10.0, 0.05));
    expect(ControlBreakdown.of(control: null, roundness: 0.5), isNull);
  });
}
