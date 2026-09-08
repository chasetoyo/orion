import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/score_drilldown.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/score_drilldowns/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_lap_bar_chart.dart';
import 'package:orion/widgets/rl_ring_gauge.dart';
import 'package:orion/widgets/rl_score_bar.dart';
import 'package:orion/widgets/rl_score_chip.dart';
import 'package:orion/widgets/rl_stat_tile.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]);
  });

  Widget host({ScriptedHttpService? http}) {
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
        home: SessionSummaryScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('a scored session shows four scores and the stat tiles', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Every figure on the card is out of ten, the overall included: a 76 next
    // to four numbers under ten reads as a different measurement rather than
    // as the same one on a longer ruler.
    expect(find.text('7.6'), findsOneWidget); // overall score
    expect(find.text('6.4'), findsOneWidget);
    expect(find.text('7.9'), findsOneWidget);
    expect(find.text('7.1'), findsOneWidget); // Control, same plain scale
    expect(find.text('5.9'), findsOneWidget);

    // The overall gauge: a dome, so the figure sits inside the arch and the
    // scale it reads against flanks the two feet.
    final List<RlRingGauge> rings = tester
        .widgetList<RlRingGauge>(find.byType(RlRingGauge))
        .toList();
    expect(rings, hasLength(1));
    expect(rings.single.value, closeTo(0.76, 0.001));
    expect(rings.single.flipped, isTrue);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);

    // The four sub-scores, each a chip in the breakdown.
    final List<RlScoreChip> chips = tester
        .widgetList<RlScoreChip>(find.byType(RlScoreChip))
        .toList();
    expect(chips, hasLength(4));
    for (final (int i, double expected) in const <double>[
      6.4,
      7.9,
      7.1,
      5.9,
    ].indexed) {
      expect(chips[i].score, closeTo(expected, 0.001));
    }

    final List<RlStatTile> tiles = tester
        .widgetList<RlStatTile>(find.byType(RlStatTile))
        .toList();
    expect(tiles, hasLength(4));
    expect(tiles[0].value, '1:28.41'); // best lap
    expect(tiles[1].value, '8'); // lap count
    expect(tiles[2].value, '12:01.84'); // total time
    expect(tiles[3].value, '118 mph'); // top speed
  });

  testWidgets('every sub-score chip opens its own drilldown', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // The whole chip is the target, not a small icon inside it: the screen
    // behind it carries the chart the score was measured from as well as the
    // paragraph a sheet used to hold on its own.
    await tester.tap(find.byType(RlScoreChip).first);
    await tester.pumpAndSettle();

    expect(find.byType(ScoreDrilldownScreen), findsOneWidget);
    expect(
      tester.widget<ScoreDrilldownScreen>(find.byType(ScoreDrilldownScreen)),
      isA<ScoreDrilldownScreen>().having(
        (ScoreDrilldownScreen screen) => screen.drilldown,
        'drilldown',
        // First in SessionScore.subScores order.
        ScoreDrilldown.pace,
      ),
    );
  });

  testWidgets('the overall gauge opens Confidence, not an overall screen', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // There is no chart behind a weighted average of four other numbers. The
    // question a headline raises is why it is what it is, and on the session
    // where it is missing entirely, that answer is the recording's.
    await tester.tap(find.byType(RlRingGauge));
    await tester.pumpAndSettle();

    expect(
      tester.widget<ScoreDrilldownScreen>(find.byType(ScoreDrilldownScreen)),
      isA<ScoreDrilldownScreen>().having(
        (ScoreDrilldownScreen screen) => screen.drilldown,
        'drilldown',
        ScoreDrilldown.confidence,
      ),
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

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      // A null score draws its chip unavailable — no number, the reason in
      // its place — rather than the ring-and-zero simplification.
      expect(find.text('No personal best here yet'), findsOneWidget);
      // Improvement needs four clean laps; the copy names its own threshold
      // rather than quoting Consistency's three.
      expect(find.text('Needs at least 4 clean laps'), findsOneWidget);

      // Pace and Improvement are null, so only Consistency and Control draw
      // a value chip.
      expect(find.byType(RlScoreChip), findsNWidgets(2));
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
    expect(
      find.text('Recording quality too low for an overall score'),
      findsOneWidget,
    );
    // The overall gauge reads zero (the null-score simplification), but the
    // four sub-score bars above it are unaffected.
    expect(find.byType(RlRingGauge), findsOneWidget);
    expect(find.byType(RlScoreChip), findsNWidgets(4));
    expect(find.text('6.4'), findsOneWidget);
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('theoretical best and actual best appear together', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.textContaining('You had a 1:26.94 in you'), findsOneWidget);
    expect(find.textContaining('You drove 1:28.41'), findsOneWidget);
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.textContaining('in you'), findsNothing);
    // The scores still render — they never depended on geometry.
    expect(find.byType(RlRingGauge), findsOneWidget);
    expect(find.byType(RlScoreChip), findsNWidgets(4));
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
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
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
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(
      host(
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

  testWidgets('the fastest lap bar is marked best and the slowest worst', (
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final RlLapBarChart chart = tester.widget<RlLapBarChart>(
      find.byType(RlLapBarChart),
    );
    final RlLapBar lap1 = chart.bars.firstWhere(
      (RlLapBar b) => b.lapNumber == 1,
    );
    final RlLapBar lap2 = chart.bars.firstWhere(
      (RlLapBar b) => b.lapNumber == 2,
    );
    expect(lap1.isBest, isTrue);
    expect(lap1.isWorst, isFalse);
    expect(lap2.isBest, isFalse);
    expect(lap2.isWorst, isTrue);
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('OPT'), findsOneWidget);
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

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('OPT'), findsNothing);
    },
  );

  testWidgets('tapping a closed lap bar pushes lap playback', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412, quality: 'clean'),
      ),
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    tester.widget<RlLapBarChart>(find.byType(RlLapBarChart)).onTapLap?.call(1);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsOneWidget);
  });

  testWidgets('an unclosed lap bar is not tappable to playback', (
    WidgetTester tester,
  ) async {
    await store.upsertLaps(sessionId, <ApiLap>[
      ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', quality: 'clean'),
      ), // no duration
    ]);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    tester.widget<RlLapBarChart>(find.byType(RlLapBarChart)).onTapLap?.call(1);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
  });

  testWidgets('a non-clean lap bar explains itself on tap', (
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final RlLapBarChart chart = tester.widget<RlLapBarChart>(
      find.byType(RlLapBarChart),
    );
    expect(
      chart.bars.firstWhere((RlLapBar b) => b.lapNumber == 2).isClean,
      isFalse,
    );

    chart.onTapLap?.call(2);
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final RlLapBarChart chart = tester.widget<RlLapBarChart>(
      find.byType(RlLapBarChart),
    );
    expect(
      chart.bars.firstWhere((RlLapBar b) => b.lapNumber == 1).isClean,
      isFalse,
    );

    chart.onTapLap?.call(1);
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining("hasn't been judged"), findsOneWidget);
  });
}
