import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_score_bar.dart';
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
                <Object?>[summaryComputingJson],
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

    expect(find.text('7.6'), findsOneWidget); // overall score
    // Confidence is not optional decoration: a 7.6 from six clean laps of
    // 10 Hz GPS is a different claim from a 7.6 from two of 3 Hz.
    expect(find.text('Confidence 71%'), findsOneWidget);

    final List<RlScoreBar> bars = tester
        .widgetList<RlScoreBar>(find.byType(RlScoreBar))
        .toList();
    expect(bars, hasLength(4));
    expect(bars.map((RlScoreBar bar) => bar.value), <double>[
      6.4,
      7.9,
      7.1,
      5.9,
    ]);

    final List<RlStatTile> tiles = tester
        .widgetList<RlStatTile>(find.byType(RlStatTile))
        .toList();
    expect(tiles, hasLength(4));
    expect(tiles[0].value, '1:28.412'); // best lap
    expect(tiles[1].value, '8'); // lap count
    expect(tiles[2].value, '12:01.840'); // total time
    expect(tiles[3].value, '118 mph'); // top speed
  });

  testWidgets('Control is drawn against its own range, not a shared 0-10', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final List<RlScoreBar> bars = tester
        .widgetList<RlScoreBar>(find.byType(RlScoreBar))
        .toList();
    // Pace shares the full 0-10 axis, so 6.4 fills 64%.
    expect(bars[0].fraction, closeTo(0.64, 0.001));
    // Control tops out near 9.7 and bottoms out near 4.6, so 7.1 is roughly
    // half of its real range rather than the 71% a shared axis would show.
    expect(bars[2].fraction, closeTo((7.1 - 4.6) / (9.7 - 4.6), 0.001));
    expect(bars[2].fraction, isNot(closeTo(0.71, 0.01)));
  });

  testWidgets('a null score shows its reason, never a number', (
    WidgetTester tester,
  ) async {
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

    // The whole point of scoring v2: neither of these renders as 0 or 5.0.
    expect(find.text('No personal best here yet'), findsOneWidget);
    // Improvement needs four clean laps; the copy names its own threshold
    // rather than quoting Consistency's three.
    expect(find.text('Needs at least 4 clean laps'), findsOneWidget);
    expect(find.text('0.0'), findsNothing);
    expect(find.text('5.0'), findsNothing);

    final List<RlScoreBar> bars = tester
        .widgetList<RlScoreBar>(find.byType(RlScoreBar))
        .toList();
    expect(bars[0].value, isNull); // Pace
    expect(bars[3].value, isNull); // Improvement
    expect(bars[0].fraction, 0);
  });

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
    expect(find.text('Confidence 18%'), findsOneWidget);
    expect(find.byType(RlScoreBar), findsNWidgets(4));
    expect(find.text('Error'), findsNothing);
  });

  testWidgets('theoretical best and actual best appear together', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.textContaining('in you'), findsNothing);
    // The scores still render — they never depended on geometry.
    expect(find.byType(RlScoreBar), findsNWidgets(4));
  });

  testWidgets('Pace is captioned with what it was measured against', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(sessionId, summary());

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('+2.11 off your best here'), findsOneWidget);
  });

  testWidgets('beating the benchmark reads as a record, not as a match', (
    WidgetTester tester,
  ) async {
    // The Pace reference excludes the session being scored, so a session
    // quicker than it has set a new best here. "Matching your best" would be
    // the one reading that undersells it.
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(overrides: <String, Object?>{'pace_reference_ms': 89_000}),
      ),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(
      find.text('0.59s quicker than your previous best here'),
      findsOneWidget,
    );
  });

  testWidgets('a scaled Pace benchmark is caveated', (
    WidgetTester tester,
  ) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(
        summaryJson(
          overrides: <String, Object?>{
            'pace_reference_source': 'personal_best_scaled',
          },
        ),
      ),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(
      find.text('+2.11 off your best here, adjusted from another car'),
      findsOneWidget,
    );
    // The scaling exponent is the backend's own least defensible constant, so
    // the estimate says it is one.
    expect(find.textContaining('scaled by power-to-weight'), findsOneWidget);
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final AppPalette palette = tester.element(find.text('Lap 1')).palette;
    // Green, not the purple the mini-sector strip uses: this row is the time
    // to beat, not a delta against one.
    expect(
      tester.widget<Text>(find.text('Lap 1')).style?.color,
      palette.success,
    );
    expect(
      tester.widget<Text>(find.text('Lap 1')).style?.color,
      isNot(palette.best),
    );
    expect(
      tester.widget<Text>(find.text('Lap 2')).style?.color,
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

    await tester.pumpWidget(host());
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

      await tester.pumpWidget(host());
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lap 1'));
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lap 1'));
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

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text('Traffic'), findsOneWidget);

    await tester.tap(find.text('Lap 2'));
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

    expect(find.text('Unjudged'), findsOneWidget);

    await tester.tap(find.text('Lap 1'));
    await tester.pumpAndSettle();

    expect(find.byType(LapPlaybackScreen), findsNothing);
    expect(find.textContaining("hasn't been judged"), findsOneWidget);
  });
}
