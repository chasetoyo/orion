import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/score_drilldown.dart';
import 'package:orion/features/sessions/presentation/score_drilldowns/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_delta_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/features/sessions/presentation/widgets/pace_gap_waterfall.dart';
import 'package:orion/features/sessions/presentation/widgets/score_drilldown_view.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_lap_strip.dart';
import 'package:orion/widgets/rl_meter_bar.dart';
import 'package:orion/widgets/rl_score_bar.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// The drilldowns, with an eye on the paths a manual pass never reaches.
///
/// The empty states and the `aligned: false` gate are the two places this
/// feature can lie to a driver — by inventing a figure the scorer declined to
/// compute, or by drawing a phone's mounting angle as a driving flaw — and both
/// need a session shaped a particular way to see at all.
void main() {
  late FakeSessionStore store;

  setUp(() {
    store = FakeSessionStore(<StoredSession>[
      storedSession(id: sessionId, trackConfigId: trackConfigId),
    ]);
  });

  /// A drilldown is one scrolling column and every one of these assertions is
  /// about what it says rather than about where it sits, so the viewport is
  /// made tall enough to build the whole list. Otherwise half of them would be
  /// testing the scroll offset of a phone that happens to be 800pt tall.
  void tallViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget host(
    ScoreDrilldown drilldown, {
    Map<String, Object?> routes = const <String, Object?>{},
  }) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[summaryComputingJson()],
            routes: <String, Object?>{
              '/opportunities': emptyOpportunitiesJson(),
              '/corners': <String, Object?>{
                'session_id': sessionId,
                'corner_count': 0,
                'corners': <Object?>[],
                'summaries': <Object?>[],
              },
              '/laps': <Object?>[],
              ...routes,
            },
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: ScoreDrilldownScreen(sessionId: sessionId, drilldown: drilldown),
      ),
    );
  }

  Future<void> load(
    WidgetTester tester,
    ScoreDrilldown drilldown, {
    Map<String, Object?>? summary,
    Map<String, Object?> routes = const <String, Object?>{},
  }) async {
    await store.upsertSummary(
      sessionId,
      ApiSessionSummary.fromJson(summary ?? summaryJson()),
    );
    tallViewport(tester);
    await tester.pumpWidget(host(drilldown, routes: routes));
    await tester.pumpAndSettle();
  }

  group('empty states are content, never a fabricated figure', () {
    testWidgets('a first visit says so instead of borrowing a benchmark', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.pace,
        summary: summaryJson(
          scoreReasons: <String, String>{'score_pace': 'no_reference'},
          overrides: <String, Object?>{
            'score_pace': null,
            'pace_reference_ms': null,
            'pace_reference_source': null,
          },
        ),
      );

      expect(find.text('First time here'), findsOneWidget);
      expect(
        find.textContaining('no lap of your own to measure this one against'),
        findsOneWidget,
      );
      // No waterfall, and above all no third bar standing in for a benchmark
      // that does not exist.
      expect(find.byType(PaceGapWaterfall), findsNothing);
      expect(find.text('5.0'), findsNothing);
    });

    testWidgets('too few clean laps names the threshold and the shortfall', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        summary: summaryJson(
          scoreReasons: <String, String>{
            'score_consistency': 'insufficient_laps',
          },
          overrides: <String, Object?>{
            'score_consistency': null,
            'clean_lap_count': 1,
          },
        ),
      );

      // Consistency needs 3 and Improvement 4, so the sentence names the one
      // that applies rather than quoting a single figure at both.
      expect(
        find.text('Consistency needs 3 clean laps. This session had 1.'),
        findsOneWidget,
      );
      expect(find.byType(RlLapStrip), findsNothing);
    });

    testWidgets('Improvement quotes its own, higher threshold', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.improvement,
        summary: summaryJson(
          scoreReasons: <String, String>{
            'score_improvement': 'insufficient_laps',
          },
          overrides: <String, Object?>{
            'score_improvement': null,
            'clean_lap_count': 2,
          },
        ),
      );

      expect(
        find.text('Improvement needs 4 clean laps. This session had 2.'),
        findsOneWidget,
      );
    });

    testWidgets('a free drive reads as a drive, not a broken session', (
      WidgetTester tester,
    ) async {
      await load(tester, ScoreDrilldown.pace, summary: freeDriveSummaryJson());

      expect(find.text('Free drive'), findsOneWidget);
      expect(find.textContaining('No laps to time'), findsOneWidget);
      // Nothing that suggests waiting: nothing is coming.
      expect(find.textContaining('check back'), findsNothing);
    });

    testWidgets('a free drive still has a Control screen to open', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.control,
        summary: freeDriveSummaryJson(),
        routes: <String, Object?>{'/analysis/gg': ggJson()},
      );

      // The only score a free drive can earn, and the reason computing a
      // free-drive summary is worth doing at all.
      expect(find.text('6.8'), findsOneWidget);
      expect(find.byType(GgPlot), findsOneWidget);
    });

    testWidgets('too little telemetry says so without blaming the driver', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.control,
        summary: summaryJson(
          scoreReasons: <String, String>{
            'score_control': 'insufficient_samples',
          },
          overrides: <String, Object?>{'score_control': null},
        ),
      );

      expect(find.text('Not enough telemetry'), findsOneWidget);
    });

    testWidgets('no friction circle pairs its reason with the mount prompt', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.control,
        summary: summaryJson(
          scoreReasons: <String, String>{'score_control': 'no_grip_envelope'},
          overrides: <String, Object?>{'score_control': null},
        ),
      );

      expect(find.text('No usable friction circle'), findsOneWidget);
      expect(find.textContaining('phone is mounted firmly'), findsOneWidget);
    });

    testWidgets('a reason this build has never heard of still explains', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        summary: summaryJson(
          scoreReasons: <String, String>{'score_consistency': 'sun_spots'},
          overrides: <String, Object?>{'score_consistency': null},
        ),
      );

      // A reason the server gave and this build cannot read is still an
      // explanation, and gets the generic sentence rather than silence.
      expect(find.text('Not scored'), findsOneWidget);
      expect(find.byType(RlLapStrip), findsNothing);
    });
  });

  group('a session analysed before the components shipped', () {
    testWidgets('Consistency draws the laps and says the spread is absent', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        summary: preReleaseSummaryJson(),
        routes: <String, Object?>{
          '/laps': <Map<String, Object?>>[
            lapJson(
              id: 'lap-1',
              lapNumber: 1,
              durationMs: 92_400,
              quality: 'clean',
            ),
            lapJson(
              id: 'lap-2',
              lapNumber: 2,
              durationMs: 92_900,
              quality: 'clean',
            ),
            lapJson(
              id: 'lap-3',
              lapNumber: 3,
              durationMs: 92_100,
              quality: 'clean',
            ),
          ],
        },
      );

      // The score is real and stays. The band around the median is not, so it
      // is left off rather than approximated from the laps on screen.
      expect(find.text('7.9'), findsOneWidget);
      expect(find.byType(RlLapStrip), findsOneWidget);
      expect(
        find.textContaining("the spread this score was computed from isn't"),
        findsOneWidget,
      );
      final RlLapStrip strip = tester.widget<RlLapStrip>(
        find.byType(RlLapStrip),
      );
      expect(strip.bandMs, isNull);
      expect(strip.medianMs, isNull);
    });

    testWidgets('Improvement draws no line it was not given', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.improvement,
        summary: preReleaseSummaryJson(),
        routes: <String, Object?>{
          '/laps': <Map<String, Object?>>[
            lapJson(
              id: 'lap-1',
              lapNumber: 1,
              durationMs: 92_400,
              quality: 'clean',
            ),
            lapJson(
              id: 'lap-2',
              lapNumber: 2,
              durationMs: 92_000,
              quality: 'clean',
            ),
          ],
        },
      );

      expect(find.textContaining('only the laps are drawn'), findsOneWidget);
      // A client-side fit would be a second implementation free to disagree
      // with the score printed above it, so there is no line at all.
      expect(tester.widget<RlLapStrip>(find.byType(RlLapStrip)).trend, isNull);
    });

    testWidgets('Confidence drops the bars it has no reading for', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.confidence,
        summary: preReleaseSummaryJson(),
      );

      // Clean laps survives; GPS and sample rate are absent rather than
      // drawn empty, which would read as a claim that both were bad.
      expect(find.byType(RlMeterBar), findsOneWidget);
      expect(find.text('6 laps'), findsOneWidget);
      expect(
        find.textContaining('GPS and sample-rate readings'),
        findsOneWidget,
      );
    });
  });

  group('Control respects the alignment gate', () {
    testWidgets('aligned draws the envelope and offers the trace', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.control,
        routes: <String, Object?>{'/analysis/gg': ggJson()},
      );

      expect(find.byType(GgPlot), findsOneWidget);
      expect(find.text('Where on track'.toUpperCase()), findsOneWidget);
    });

    testWidgets('aligned: false suppresses the diagram entirely', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.control,
        routes: <String, Object?>{'/analysis/gg': ggJson(aligned: false)},
      );

      // The worst thing this screen could do is render a rotated blob as a
      // driving flaw, so the plot is gone rather than merely captioned.
      expect(find.byType(GgPlot), findsNothing);
      expect(
        find.textContaining("Axes are the phone's, not the car's"),
        findsOneWidget,
      );
      expect(find.textContaining('how the phone was angled'), findsOneWidget);
      // Nor is the lateral-G trace offered: it is measured in the same axes.
      expect(find.text('Where on track'.toUpperCase()), findsNothing);

      // The two halves are rotation-invariant magnitudes and survive.
      expect(find.byType(RlScoreBar), findsNWidgets(2));
      expect(find.text('6.2'), findsOneWidget);
      expect(find.text('8.4'), findsOneWidget);
    });
  });

  group('the ranked lists', () {
    testWidgets('Consistency ranks by spread, not by time available', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        routes: <String, Object?>{'/opportunities': opportunitiesJson()},
      );

      // Segment 2 leads on spread (510ms) where segment 5 leads on loss —
      // the same array, ranked by Consistency's question rather than Pace's.
      expect(find.text('swings ±0.51s'), findsOneWidget);
      expect(find.text('lap 9 to lap 3'), findsOneWidget);
      final DrilldownPlaces places = tester.widget<DrilldownPlaces>(
        find.byType(DrilldownPlaces),
      );
      expect(places.places.first.label, 'Segment 2');
    });

    testWidgets('a ranked list never runs past three rows', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        routes: <String, Object?>{'/opportunities': opportunitiesJson()},
      );

      expect(DrilldownPlaces.maxPlaces, 3);
      final DrilldownPlaces places = tester.widget<DrilldownPlaces>(
        find.byType(DrilldownPlaces),
      );
      expect(places.places.length, lessThanOrEqualTo(3));
    });

    testWidgets('a row deep-links to the worst lap against the best', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        routes: <String, Object?>{'/opportunities': opportunitiesJson()},
      );

      // The driver's own two attempts at the same stretch, in the order the
      // overlay wants them: the lap examined is the slow one.
      final DrilldownPlaces places = tester.widget<DrilldownPlaces>(
        find.byType(DrilldownPlaces),
      );
      expect(places.places.first.onTap, isNotNull);

      await tester.tap(find.text('Segment 2'));
      await tester.pumpAndSettle();

      final SessionDeltaScreen delta = tester.widget<SessionDeltaScreen>(
        find.byType(SessionDeltaScreen),
      );
      expect(delta.lapNumber, 9);
      expect(delta.referenceLapNumber, 3);
    });

    testWidgets('a row with one lap at both ends does not open a flat line', (
      WidgetTester tester,
    ) async {
      final Map<String, Object?> json = opportunitiesJson();
      final List<Map<String, Object?>> segments =
          (json['opportunities']! as List<Object?>)
              .cast<Map<String, Object?>>();
      // Best and worst on the same lap: an overlay of a lap on itself draws
      // nothing, so the row stays inert rather than tappable-but-dead.
      segments[1]['worst_lap_number'] = segments[1]['best_lap_number'];

      await load(
        tester,
        ScoreDrilldown.consistency,
        routes: <String, Object?>{'/opportunities': json},
      );

      final DrilldownPlaces places = tester.widget<DrilldownPlaces>(
        find.byType(DrilldownPlaces),
      );
      expect(places.places.first.onTap, isNull);
    });

    testWidgets('a layout with no segments says so rather than showing zero', (
      WidgetTester tester,
    ) async {
      await load(tester, ScoreDrilldown.consistency);

      expect(
        find.textContaining('no split lines or corners recorded'),
        findsOneWidget,
      );
    });
  });

  group('the figures keep their own scales', () {
    testWidgets('a sub-score is out of ten to one decimal, never a percent', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.consistency,
        routes: <String, Object?>{
          '/opportunities': opportunitiesJson(),
          '/laps': <Map<String, Object?>>[
            lapJson(
              id: 'lap-1',
              lapNumber: 1,
              durationMs: 88_412,
              quality: 'clean',
            ),
          ],
        },
      );

      expect(find.text('7.9'), findsOneWidget);
      expect(find.text('79%'), findsNothing);
      // The spread is the sentence a driver can act on; the rMAD behind it
      // never reaches the screen.
      expect(find.text('±0.42s around 1:28.41'), findsOneWidget);
      expect(find.textContaining('0.0046'), findsNothing);
    });

    testWidgets('confidence is 0-1 to two decimals, not a score out of ten', (
      WidgetTester tester,
    ) async {
      await load(tester, ScoreDrilldown.confidence);

      expect(find.text('0.71'), findsOneWidget);
      expect(find.text('7.1'), findsNothing);
      expect(find.textContaining('Above the 0.30 floor'), findsOneWidget);
      expect(find.text('±4.2 m'), findsOneWidget);
      expect(find.text('9.6 Hz'), findsOneWidget);
    });

    testWidgets('a withheld overall reads as a floor, not as an error', (
      WidgetTester tester,
    ) async {
      await load(
        tester,
        ScoreDrilldown.confidence,
        summary: lowConfidenceSummaryJson(),
      );

      expect(find.text('0.18'), findsOneWidget);
      expect(find.textContaining('Below the 0.30 floor'), findsOneWidget);
      expect(find.text('Error'), findsNothing);
    });
  });

  testWidgets('Pace draws two bars when the layout has no theoretical best', (
    WidgetTester tester,
  ) async {
    await load(
      tester,
      ScoreDrilldown.pace,
      summary: summaryJson(
        overrides: <String, Object?>{'theoretical_best_ms': null},
      ),
    );

    final PaceGapWaterfall waterfall = tester.widget<PaceGapWaterfall>(
      find.byType(PaceGapWaterfall),
    );
    // Two bars, not a placeholder third: there is no lap the segments say was
    // available, so there is nothing to draw one from.
    expect(waterfall.bars, hasLength(2));
    expect(
      find.textContaining('no segments, so there\'s no theoretical best'),
      findsOneWidget,
    );
  });

  testWidgets('Pace names the estimated benchmark as an estimate', (
    WidgetTester tester,
  ) async {
    await load(
      tester,
      ScoreDrilldown.pace,
      summary: summaryJson(
        overrides: <String, Object?>{
          'pace_reference_source': 'personal_best_scaled',
        },
      ),
    );

    expect(find.textContaining('Not a measurement.'), findsOneWidget);
  });
}
