import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/session_analysis_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/sector_loss_map.dart';
import 'package:orion/features/sessions/presentation/widgets/sector_speed_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_scrubber.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// One lap east along the equator, 90 equal steps. The layout has no split
/// lines, so it is measured in three parts of 30 steps with phases of 10.
/// [slow] names steps that take half a second longer, at 41 mph.
List<ApiTelemetrySample> _lap({int steps = 90, bool Function(int step)? slow}) {
  double elapsed = 0;
  return <ApiTelemetrySample>[
    for (int i = 0; i <= steps; i++)
      ApiTelemetrySample(
        id: '$i',
        sessionId: sessionId,
        elapsedS: () {
          final double at = elapsed;
          elapsed += slow?.call(i) ?? false ? 1.05 : 1;
          return at;
        }(),
        lat: 0,
        lng: i * 0.0001,
        speedMph: slow?.call(i) ?? false ? 41 : 60,
      ),
  ];
}

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required Map<int, List<ApiTelemetrySample>> laps,
    Set<int> unclosed = const <int>{},
    Widget home = const SessionAnalysisScreen(sessionId: sessionId),
    Map<int, List<ApiTelemetrySample>> older =
        const <int, List<ApiTelemetrySample>>{},
    String? saved,
  }) async {
    final FakeSessionStore store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackConfigId: 'club',
        startedAt: DateTime.utc(2026, 7, 20, 14),
        summary: const StoredSessionSummary(
          isDetailed: true,
          bestLapMs: 90_500,
          scoreOverall: 7,
        ),
      ),
      if (older.isNotEmpty)
        storedSession(
          id: 'older',
          trackConfigId: 'club',
          startedAt: DateTime(2026, 6, 3, 14),
        ),
    ]);
    for (final (String id, Map<int, List<ApiTelemetrySample>> driven)
        in <(String, Map<int, List<ApiTelemetrySample>>)>[
          (sessionId, laps),
          if (older.isNotEmpty) ('older', older),
        ]) {
      await store.seedLaps(id, <ApiLap>[
        for (final MapEntry<int, List<ApiTelemetrySample>> lap
            in driven.entries)
          ApiLap(
            id: '$id-${lap.key}',
            sessionId: id,
            lapNumber: lap.key,
            quality: unclosed.contains(lap.key)
                ? LapQuality.unclassified
                : LapQuality.clean,
            durationMs: unclosed.contains(lap.key)
                ? null
                : (lap.value.last.elapsedS * 1000).round(),
          ),
      ]);
      for (final MapEntry<int, List<ApiTelemetrySample>> lap
          in driven.entries) {
        await store.seedSamples(id, lap.key, lap.value);
      }
    }
    final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
    if (saved != null) {
      await prefs.setString('analysis.reference.$sessionId', saved);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(<Object?>[]),
          ),
          keyValueStoreProvider.overrideWithValue(prefs),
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

  Future<void> openData(WidgetTester tester) async {
    final Finder toggle = find.text('Show speed data');
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  // Lap 1 is slow through the middle of part 2, lap 2 at the end of part 1
  // and all over part 3. Lap 1 is the quicker of the two.
  final Map<int, List<ApiTelemetrySample>> twoLaps =
      <int, List<ApiTelemetrySample>>{
        1: _lap(slow: (int i) => i >= 40 && i < 50),
        2: _lap(slow: (int i) => (i >= 18 && i < 28) || i >= 62),
      };

  testWidgets('names the change, the evidence and where the time went', (
    WidgetTester tester,
  ) async {
    await pump(tester, laps: twoLaps);

    expect(find.text('You can save 0.50s'), findsOneWidget);
    expect(find.text('On lap 1, your quickest clean lap'), findsOneWidget);
    expect(find.text('Part 2'), findsOneWidget);
    expect(find.text('Carry more speed through the middle'), findsOneWidget);
    expect(find.text('41 mph'), findsOneWidget);
    expect(find.text('Your lowest speed'), findsOneWidget);
    expect(find.text('60 mph'), findsOneWidget);
    expect(find.text('On Lap 2'), findsOneWidget);
    // Only one part lost time, so there is no biggest to point at.
    expect(find.textContaining('Biggest loss'), findsNothing);

    // The chart and the split stay shut until asked for.
    expect(find.byType(SectorSpeedChart), findsNothing);
    await openData(tester);
    expect(find.byType(SectorSpeedChart), findsOneWidget);
    // All of it in the middle, and the three phases add up to the sector.
    expect(find.text('+0.50s'), findsNWidgets(2));
    expect(find.text('+0.00s'), findsNWidgets(2));
    expect(find.text('On pace'), findsNWidgets(2));

    await tester.tap(find.text('Hide speed data'));
    await tester.pumpAndSettle();
    expect(find.byType(SectorSpeedChart), findsNothing);
  });

  testWidgets('the speed chart reads both laps where it is dragged', (
    WidgetTester tester,
  ) async {
    await pump(tester, laps: twoLaps);
    await openData(tester);
    final Finder chart = find.byType(SectorSpeedChart);
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();

    // Opens on the widest gap: 41 mph against the quicker lap's 60.
    Finder reading(String text) =>
        find.descendant(of: chart, matching: find.text(text));
    expect(reading('41 mph'), findsOneWidget);
    expect(reading('60 mph'), findsOneWidget);

    // The entry, where both laps did the same speed.
    final Rect box = tester.getRect(chart);
    await tester.tapAt(box.bottomLeft + const Offset(10, -20));
    await tester.pumpAndSettle();
    expect(reading('60 mph'), findsNWidgets(2));
  });

  testWidgets('a number on the map brings its card into view', (
    WidgetTester tester,
  ) async {
    await pump(tester, laps: twoLaps);
    final Finder card = find.text('Part 3');
    final double before = tester.getTopLeft(card).dy;

    // The fixture's lap is a straight line, so part 3's number is five sixths
    // of the way along it, halfway down the map.
    final Rect map = tester.getRect(
      find.descendant(
        of: find.byType(SectorLossMap),
        matching: find.byType(RlMap),
      ),
    );
    await tester.tapAt(Offset(map.left + map.width * 0.82, map.center.dy));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(card).dy, lessThan(before));
  });

  testWidgets('an unfinished in-lap is never the quickest lap', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      laps: <int, List<ApiTelemetrySample>>{...twoLaps, 3: _lap(steps: 30)},
      unclosed: <int>{3},
    );

    expect(find.text('On lap 1, your quickest clean lap'), findsOneWidget);
    expect(find.text('You can save 0.50s'), findsOneWidget);
  });

  testWidgets('one clean lap has nothing to be compared with', (
    WidgetTester tester,
  ) async {
    await pump(tester, laps: <int, List<ApiTelemetrySample>>{1: twoLaps[1]!});

    expect(
      find.text('Coaching needs two clean laps with telemetry.'),
      findsOneWidget,
    );
  });

  testWidgets('choosing a lap measures against it', (
    WidgetTester tester,
  ) async {
    await pump(tester, laps: twoLaps);

    await tester.tap(find.text('vs best sectors'));
    await tester.pumpAndSettle();
    // The analysed lap itself is not on offer.
    Finder offered(String lap) =>
        find.descendant(of: find.byType(RlSheet), matching: find.text(lap));
    expect(offered('Lap 1'), findsNothing);
    await tester.tap(offered('Lap 2'));
    await tester.pumpAndSettle();

    expect(find.textContaining('quicker than Lap 2'), findsOneWidget);
    expect(find.text('vs Lap 2'), findsOneWidget);

    await tester.tap(find.text('vs Lap 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my best sectors'));
    await tester.pumpAndSettle();
    expect(find.text('vs best sectors'), findsOneWidget);
    expect(find.text('You can save 0.50s'), findsOneWidget);
  });

  testWidgets('a lap from another session is measured, and named by its day', (
    WidgetTester tester,
  ) async {
    // Quick everywhere, so the whole half second is on offer.
    await pump(
      tester,
      laps: twoLaps,
      older: <int, List<ApiTelemetrySample>>{7: _lap()},
    );
    await tester.tap(find.text('vs best sectors'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('3 Jun 2026'));
    await tester.tap(find.text('3 Jun 2026'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lap 7'));
    await tester.tap(find.text('Lap 7'));
    await tester.pumpAndSettle();

    expect(find.text('vs Lap 7'), findsOneWidget);
    expect(find.text('3 Jun'), findsOneWidget);
    expect(find.text('You can save 0.50s'), findsOneWidget);
    expect(find.text('On Lap 7, 3 Jun'), findsOneWidget);
  });

  testWidgets('a chosen lap with no telemetry says so', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      laps: twoLaps,
      older: <int, List<ApiTelemetrySample>>{7: _lap(steps: 0)},
      saved: 'older/7',
    );
    expect(find.text("Couldn't load that lap."), findsOneWidget);
    expect(find.text('vs best sectors'), findsOneWidget);
  });

  testWidgets('the lap plays back on the map', (WidgetTester tester) async {
    await pump(tester, laps: twoLaps);
    double progress() =>
        tester.widget<RlScrubber>(find.byType(RlScrubber)).progress;
    expect(progress(), 0);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 45));
    expect(progress(), closeTo(0.5, 0.01));
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pumpAndSettle();
  });

  testWidgets('the session summary opens it', (WidgetTester tester) async {
    await pump(
      tester,
      laps: twoLaps,
      home: const SessionSummaryScreen(sessionId: sessionId),
    );

    final Finder card = find.text('What to change next');
    await tester.scrollUntilVisible(card, 300);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(find.byType(SessionAnalysisScreen), findsOneWidget);
  });
}
