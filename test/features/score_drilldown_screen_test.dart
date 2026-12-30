import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/core/units/measurement_labels.dart';
import 'package:orion/features/sessions/application/score_notes.dart';
import 'package:orion/features/sessions/presentation/driver_score_screen.dart';
import 'package:orion/features/sessions/presentation/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_graph.dart';
import 'package:orion/features/sessions/presentation/widgets/screen_explanation.dart';
import 'package:orion/features/sessions/presentation/widgets/speed_chart.dart';
import 'package:orion/features/sessions/presentation/widgets/time_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/widgets/rl_title_bar.dart';

import '../support/scored_session.dart';
import '../support/session_fixtures.dart';

String _clock(int ms) => LapTime.fromMilliseconds(ms).shortLabel;

void main() {
  Future<void> pump(
    WidgetTester tester,
    SessionScore score, {
    StoredSessionSummary? current,
    Map<String, Object?>? routes,
    double textScale = 1,
  }) async {
    // Tall enough to hold a whole page, so nothing has to be scrolled to.
    tester.view
      ..physicalSize = const Size(402, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: await ScoredSession.overrides(
          current: current,
          routes: routes,
        ),
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: score == SessionScore.overall
              ? const DriverScoreScreen(sessionId: sessionId)
              : ScoreDrilldownScreen(sessionId: sessionId, score: score),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final SessionScore score in SessionScore.values) {
    testWidgets('${score.name} says what it is, and no track name', (
      WidgetTester tester,
    ) async {
      await pump(tester, score);
      final ScreenExplanation about = ScreenExplanation.score(
        score,
        AppStrings.of(tester.element(find.byType(ExplanationLine))),
      );
      expect(find.text(about.line), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RlTitleBar),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(ExplanationButton));
      await tester.pumpAndSettle();
      expect(find.text(about.measures), findsOneWidget);
      expect(find.text(about.means), findsOneWidget);
      // How a score is worked out stays out of the app.
      expect(find.text('How it’s measured'), findsNothing);
    });
  }

  group('driver score', () {
    testWidgets('orders the scores by weight and opens each one', (
      WidgetTester tester,
    ) async {
      await pump(tester, SessionScore.overall);

      expect(find.text('Good'), findsOneWidget);
      expect(find.textContaining('/100'), findsNothing);
      Offset at(String name) => tester.getTopLeft(find.text(name));
      expect(at('Pace').dy, at('Consistency').dy);
      expect(at('Pace').dx, lessThan(at('Consistency').dx));
      expect(at('Control').dy, greaterThan(at('Pace').dy));
      expect(at('Control').dx, lessThan(at('Execution').dx));
      expect(at('Improvement').dy, greaterThan(at('Execution').dy));
      expect(find.text('−0.84s'), findsOneWidget);
      expect(find.text('1.18 g peak'), findsOneWidget);

      await tester.tap(find.text('Consistency'));
      await tester.pumpAndSettle();
      expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
      expect(find.byType(TimeChart), findsOneWidget);
    });

    testWidgets('a missing score says why, and sectors a layout lacks are not '
        'mentioned', (WidgetTester tester) async {
      await pump(
        tester,
        SessionScore.overall,
        current: const StoredSessionSummary(
          isDetailed: true,
          scoreConsistency: 8.9,
          scoreReasons: ScoreReasons(<String, String>{
            'score_overall': 'low_confidence',
            'score_pace': 'no_reference',
            'score_execution': 'no_segments',
          }),
        ),
      );

      expect(find.text('No personal best here yet'), findsOneWidget);
      expect(find.text('Not enough data for an overall score'), findsOneWidget);
      expect(find.text('Execution'), findsNothing);
    });
  });

  for (final SessionScore score in SessionScore.values) {
    testWidgets('${score.name} fits in large text', (
      WidgetTester tester,
    ) async {
      await pump(tester, score, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }

  group('pace', () {
    testWidgets('is one point a day, and lists the chosen day', (
      WidgetTester tester,
    ) async {
      await pump(tester, SessionScore.pace);

      final TimeChart chart = tester.widget(find.byType(TimeChart));
      // Seven sessions on six days.
      expect(chart.points, hasLength(6));
      expect(chart.selected, 5);
      expect(find.text('Sessions on 28 Dec'), findsOneWidget);
      expect(find.text('Since March'), findsOneWidget);
      // Latest first.
      final int best = ScoredSession.lapMs(ScoredSession.bestLap);
      expect(
        tester.getTopLeft(find.text('2:00 PM')).dy,
        lessThan(tester.getTopLeft(find.text('9:30 AM')).dy),
      );
      expect(find.text(_clock(best + 1100)), findsOneWidget);

      chart.onSelected(0);
      await tester.pumpAndSettle();
      expect(find.text('Sessions on 9 Mar'), findsOneWidget);
      expect(find.text(_clock(best + 1100)), findsNothing);
    });

    testWidgets('a first day is one point a session', (
      WidgetTester tester,
    ) async {
      final int best = ScoredSession.lapMs(ScoredSession.bestLap);
      await pump(
        tester,
        SessionScore.pace,
        routes: <String, Object?>{
          ...ScoredSession.routes,
          '/me/progress': <String, Object?>{
            'track_config_id': trackConfigId,
            'points': <Map<String, Object?>>[
              for (final (String id, int hour, int ms) in <(String, int, int)>[
                ('earlier', 9, best + 7520),
                (sessionId, 14, best),
              ])
                <String, Object?>{
                  'session_id': id,
                  'session_date': DateTime(
                    2025,
                    12,
                    28,
                    hour,
                  ).toUtc().toIso8601String(),
                  'best_lap_ms': ms,
                  'lap_id': 'lap-$id',
                  'clean_lap_count': 8,
                },
            ],
          },
        },
      );

      final TimeChart chart = tester.widget(find.byType(TimeChart));
      expect(
        <String>[for (final TimeChartPoint p in chart.points) p.label],
        <String>['9:00 AM', '2:00 PM'],
      );
      expect(chart.selected, 1);
      chart.onSelected(0);
      await tester.pumpAndSettle();
      // Both sessions are still listed, whichever dot is picked.
      expect(find.text('Sessions on 28 Dec'), findsOneWidget);
      expect(find.text(_clock(best)), findsOneWidget);
    });

    testWidgets('a first visit has a list and no chart', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        SessionScore.pace,
        current: StoredSessionSummary(
          isDetailed: true,
          bestLapMs: ScoredSession.lapMs(ScoredSession.bestLap),
          scoreReasons: const ScoreReasons(<String, String>{
            'score_pace': 'no_reference',
          }),
        ),
        routes: <String, Object?>{
          ...ScoredSession.routes,
          '/me/progress': <String, Object?>{
            'track_config_id': trackConfigId,
            'points': <Map<String, Object?>>[
              <String, Object?>{
                'session_id': sessionId,
                'session_date': DateTime(
                  2025,
                  12,
                  28,
                  14,
                ).toUtc().toIso8601String(),
                'best_lap_ms': ScoredSession.lapMs(ScoredSession.bestLap),
                'lap_id': 'lap-9',
                'clean_lap_count': 8,
              },
            ],
          },
        },
      );

      expect(find.text('No personal best here yet'), findsOneWidget);
      expect(find.byType(TimeChart), findsNothing);
      expect(find.text('Sessions on 28 Dec'), findsOneWidget);
      expect(find.textContaining('Since'), findsNothing);
    });
  });

  testWidgets('consistency charts every raced lap, and the sectors follow it', (
    WidgetTester tester,
  ) async {
    await pump(tester, SessionScore.consistency);

    final TimeChart chart = tester.widget(find.byType(TimeChart));
    // Neither the out lap nor the one that never closed; the lap in traffic
    // is there.
    expect(
      <String>[for (final TimeChartPoint p in chart.points) p.label],
      <String>[for (int i = 1; i <= 11; i++) '$i'],
    );
    expect(chart.selected, ScoredSession.bestLap - 1);
    expect(find.text(_clock(ScoredSession.sectorMs(9, 2))), findsOneWidget);
    expect(find.text('Corner speed'), findsOneWidget);
    // Five of the six turns.
    expect(find.textContaining(RegExp(r'^Turn \d')), findsNWidgets(5));

    chart.onSelected(0);
    await tester.pumpAndSettle();
    expect(find.text('Lap 1'), findsNWidgets(2));
    expect(find.text(_clock(ScoredSession.sectorMs(1, 2))), findsOneWidget);
  });

  group('improvement', () {
    for (final (double value, bool drawsTrend) in <(double, bool)>[
      (8.4, true),
      // Shown as 50: the server found nothing beyond ordinary variation.
      (5.04, false),
      // The server's fit went the other way, so ours is not quoted.
      (3.0, false),
    ]) {
      testWidgets('a score of $value only quotes a trend it agrees with', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          SessionScore.improvement,
          current: StoredSessionSummary(
            isDetailed: true,
            bestLapMs: ScoredSession.lapMs(ScoredSession.bestLap),
            scoreImprovement: value,
          ),
        );

        expect(
          tester.widget<TimeChart>(find.byType(TimeChart)).trend,
          drawsTrend ? isNotNull : isNull,
        );
        expect(
          find.textContaining('s a lap'),
          drawsTrend ? findsOneWidget : findsNothing,
        );
        expect(find.text('First 3 laps'), findsOneWidget);
        expect(find.byType(LapGraph), findsNWidgets(4));
      });
    }

    testWidgets('a withheld score explains itself and draws no chart', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        SessionScore.improvement,
        current: const StoredSessionSummary(
          isDetailed: true,
          scoreReasons: ScoreReasons(<String, String>{
            'score_improvement': 'insufficient_laps',
          }),
        ),
      );

      expect(find.text('Not enough clean laps'), findsOneWidget);
      expect(find.byType(TimeChart), findsNothing);
    });
  });

  group('control', () {
    final Finder circle = find.descendant(
      of: find.byType(GgPlot),
      matching: find.byType(AspectRatio),
    );

    testWidgets(
      'opens on the figure from the card and reads out a tapped one',
      (WidgetTester tester) async {
        await pump(tester, SessionScore.control);

        expect(find.text('Typical peak, all directions'), findsOneWidget);
        expect(find.text('1.18 g'), findsOneWidget);
        expect(find.text('62'), findsOneWidget);
        expect(find.text('82'), findsOneWidget);
        expect(find.text('Lap 9'), findsOneWidget);
        expect(find.textContaining('% of lap'), findsNWidgets(3));

        await tester.tapAt(tester.getCenter(circle) + const Offset(40, 0));
        await tester.pumpAndSettle();
        expect(find.text('Typical peak, turning right'), findsOneWidget);
        expect(find.text('1.02 g'), findsOneWidget);
        expect(find.text('1.18 g overall'), findsOneWidget);

        await tester.tapAt(tester.getCenter(circle) + const Offset(40, 0));
        await tester.pumpAndSettle();
        expect(find.text('Typical peak, all directions'), findsOneWidget);
      },
    );

    testWidgets('an unaligned session names no directions and no lap', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        SessionScore.control,
        routes: <String, Object?>{
          ...ScoredSession.routes,
          '/analysis/gg': ggJson(aligned: false),
        },
      );

      await tester.tapAt(tester.getCenter(circle) + const Offset(-30, 30));
      await tester.pumpAndSettle();
      expect(find.text('Typical peak, this direction'), findsOneWidget);
      expect(find.text('0.42 g'), findsOneWidget);
      expect(find.textContaining("couldn't tell"), findsOneWidget);
      expect(find.text('Brake'), findsNothing);
      expect(find.textContaining('% of lap'), findsNothing);
    });

    testWidgets('a session scored before the halves existed leaves them out', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        SessionScore.control,
        current: const StoredSessionSummary(
          isDetailed: true,
          topAccelG: 1.32,
          scoreControl: 7.0,
        ),
      );

      expect(find.text('Smoothness'), findsNothing);
      // The wheel borrows its own peak, never the figure with gravity in it.
      expect(find.text('1.18 g'), findsOneWidget);
    });
  });

  group('execution', () {
    testWidgets('compares the best lap with the best sectors', (
      WidgetTester tester,
    ) async {
      await pump(tester, SessionScore.execution);

      final int best = ScoredSession.lapMs(9);
      final int loss = ScoreNotes.gapMs(best, ScoredSession.optimalMs);
      expect(find.text(ScoreNotes.signedSeconds(loss)), findsOneWidget);
      expect(find.text(_clock(ScoredSession.optimalMs)), findsOneWidget);
      expect(
        tester.widget<SpeedChart>(find.byType(SpeedChart)).dividersM,
        hasLength(3),
      );

      // Lap 9 drove the best first sector, and lost time in the third.
      await tester.tap(find.text('S1').first);
      await tester.pumpAndSettle();
      expect(find.text('Sector 1'), findsOneWidget);
      expect(find.text('Best'), findsOneWidget);

      await tester.tap(find.text('S3').first);
      await tester.pumpAndSettle();
      expect(
        find.text(
          ScoreNotes.signedSeconds(
            ScoreNotes.gapMs(
              ScoredSession.sectorMs(9, 2),
              ScoredSession.bestSectorMs(2),
            ),
          ),
        ),
        findsOneWidget,
      );
      final SpeedChart zoomed = tester.widget(find.byType(SpeedChart));
      expect(
        <String>[for (final SpeedChartLabel l in zoomed.labels) l.text],
        <String>['T4', 'T5'],
      );
      // Slower through turn 4 than the best pass.
      final int slowest = zoomed.lap.indexed
          .reduce(((int, double?) a, (int, double?) b) => a.$2! < b.$2! ? a : b)
          .$1;
      expect(zoomed.lap[slowest], lessThan(zoomed.best[slowest]! - 3));
    });

    testWidgets('keeps its figures when nothing was lost', (
      WidgetTester tester,
    ) async {
      final int best = ScoredSession.lapMs(9);
      await pump(
        tester,
        SessionScore.execution,
        current: StoredSessionSummary(
          isDetailed: true,
          bestLapMs: best,
          // Timed apart from the lap, so it can land a hair over.
          theoreticalBestMs: best + 3,
          scoreExecution: 10,
        ),
      );
      expect(find.text('Best'), findsOneWidget);
      expect(find.text(_clock(best)), findsNWidgets(3));
    });
  });

  test('a gap matches the two times it is between', () {
    // 1:14.02 and 1:13.67, though they are 343 ms apart.
    expect(ScoreNotes.gapMs(74_020, 73_677), 350);
  });

  test('signed seconds keep a true minus and the sign on a tie', () {
    expect(ScoreNotes.signedSeconds(-960), '−0.96');
    expect(ScoreNotes.signedSeconds(350), '+0.35');
    expect(ScoreNotes.signedSeconds(0), '+0.00');
  });
}
