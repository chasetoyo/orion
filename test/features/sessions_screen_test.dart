import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/sessions_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_route_mark.dart';
import 'package:orion/features/shell/presentation/widgets/tab_header.dart';
import 'package:orion/features/tracks/presentation/widgets/track_layout_mark.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_list_row.dart';
import 'package:orion/widgets/rl_notice.dart';
import 'package:orion/widgets/rl_refresh_control.dart';
import 'package:orion/widgets/rl_score_chip.dart';
import 'package:orion/widgets/rl_search_field.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

StoredSessionSummary _summary({int? bestLapMs, double? scoreOverall}) {
  return StoredSessionSummary(bestLapMs: bestLapMs, scoreOverall: scoreOverall);
}

final List<StoredSession> _catalog = <StoredSession>[
  storedSession(
    id: 'summit-session',
    startedAt: DateTime.utc(2026, 7, 20),
    summary: _summary(bestLapMs: 88412, scoreOverall: 8.4),
  ),
  storedSession(
    id: 'barber-session',
    trackName: 'Barber Motorsports Park',
    configName: 'Full Course',
    startedAt: DateTime.utc(2026, 6),
    summary: _summary(bestLapMs: 90000, scoreOverall: 6.2),
  ),
  storedSession(
    id: 'low-score-session',
    trackName: 'Allsports Grand Prix',
    configName: 'Default',
    startedAt: DateTime.utc(2026, 5),
    summary: _summary(bestLapMs: 45231, scoreOverall: 3.1),
  ),
  storedSession(
    id: 'unscored-session',
    trackName: 'Willow Springs',
    configName: 'Big Willow',
    startedAt: DateTime.utc(2026, 4),
  ),
  storedSession(
    id: 'unknown-track-session',
    trackName: null,
    configName: null,
    startedAt: DateTime.utc(2026, 3),
    // Past the server's retry cap: nothing is working on this one any more.
    summaryStatus: SummaryStatus.failed,
    summaryAttempts: SummaryStatus.maxAttempts,
  ),
];

Widget _host({
  List<StoredSession>? sessions,
  ScriptedHttpService? http,
  FakeRecordingStore? recordings,
}) {
  return ProviderScope(
    overrides: <Override>[
      sessionStoreProvider.overrideWithValue(
        FakeSessionStore(sessions ?? _catalog),
      ),
      trackStoreProvider.overrideWithValue(FakeTrackStore()),
      roadMapTileSourceProvider.overrideWith(
        (Ref ref, Brightness brightness) => FakeMapTileSource(),
      ),
      // Without this the list reaches the real drift database looking for
      // local recordings. It survives that today only because recordings are
      // read best-effort, which is not a thing to rely on in a test.
      recordingStoreProvider.overrideWithValue(
        recordings ?? FakeRecordingStore(),
      ),
      // The screen kicks off a sync on first build; give it something inert.
      httpServiceProvider.overrideWithValue(
        http ??
            ScriptedHttpService(<Object?>[
              <String, Object?>{'sessions': <Object?>[]},
            ]),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const Scaffold(body: SessionsScreen()),
    ),
  );
}

/// Overscroll past the top and release, in small steps with a pump between
/// each — `CupertinoSliverRefreshControl` resolves its drag/armed/refresh
/// states against the gesture's progression, and a single teleporting
/// `tester.drag` doesn't reliably walk it through those states the way a
/// real, gradual pull does.
Future<void> _pullToRefresh(WidgetTester tester) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(find.byType(CustomScrollView)),
  );
  for (int i = 0; i < 10; i++) {
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
  await tester.pumpAndSettle();
}

/// The band colour, read from the figure itself: the chip's own fill is only
/// a wash of it.
Color _scoreChipColor(WidgetTester tester, Finder chip) {
  final Text text = tester.widget<Text>(
    find.descendant(of: chip, matching: find.byType(Text)),
  );
  return text.style!.color!;
}

/// The grey chip on a session that has no score.
final Finder _dashChip = find.byWidgetPredicate(
  (Widget w) => w is RlScoreChip && w.score == null,
);

void _tall(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('the list', () {
    testWidgets('shows track, config, date and best lap', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Summit Point'), findsOneWidget);
      expect(find.textContaining('Club'), findsOneWidget);
      // Full thousandths, as the design lists them.
      expect(find.text('1:28.412'), findsOneWidget);
    });

    testWidgets('the plus button opens the import sheet', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Import a session'));
      await tester.pumpAndSettle();

      expect(find.text('Choose a file'), findsOneWidget);
    });

    testWidgets('divides itself into a section per month', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      // Five sessions, five different days — the point of the heading is that
      // a track day with three sessions on it would collapse to one.
      // Sessions share a section by calendar month; these five fall in
      // five different ones.
      expect(find.byType(RlSectionHeader), findsNWidgets(5));
    });

    testWidgets('each row carries its circuit outline', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      // The catalogue isn't stocked here, so every one of these is the
      // placeholder outline — what matters is that the row reserves the slot.
      expect(find.byType(TrackLayoutMark), findsNWidgets(5));
    });

    testWidgets('an unknown-track session reads as such, not blank', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Unknown track'), findsOneWidget);
    });

    testWidgets('a session with no summary shows a scoring state', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      // Both have no summary; only the one the server gave up on gets a dash.
      expect(find.text('Scoring…'), findsOneWidget);
      expect(_dashChip, findsOneWidget);
    });

    testWidgets('an analysed session with no score gets a dash', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      StoredSession unscored(String id, String? reason) => storedSession(
        id: id,
        startedAt: DateTime.utc(2026, 7, 20),
        summary: StoredSessionSummary(
          bestLapMs: 88412,
          scoreReasons: ScoreReasons(<String, String>{
            'score_overall': ?reason,
          }),
        ),
      );
      await tester.pumpWidget(
        _host(
          sessions: <StoredSession>[
            unscored('low', 'low_confidence'),
            unscored('none', 'no_subscores'),
            unscored('new', 'a_new_reason'),
            unscored('older-server', null),
            // Says free drive even where the type did not come through.
            unscored('free', 'not_scored_free_drive'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Every one but the free drive, whatever the reason.
      expect(_dashChip, findsNWidgets(4));
      expect(find.text('Scoring…'), findsNothing);
    });

    testWidgets('a free drive never shows a scoring state', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(
        _host(
          sessions: <StoredSession>[
            storedSession(
              id: 'free-drive-session',
              trackName: null,
              configName: null,
              startedAt: DateTime.utc(2026, 12, 19),
              sessionType: SessionType.freeDrive,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Free drive'), findsOneWidget);
      expect(find.text('Scoring…'), findsNothing);
      expect(find.byType(RlScoreChip), findsNothing);
    });

    testWidgets('a free drive draws its route, not the undriven ring', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(
        _host(
          http: ScriptedHttpService(
            <Object?>[
              <String, Object?>{'sessions': <Object?>[]},
            ],
            routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
          ),
          sessions: <StoredSession>[
            storedSession(
              id: 'free-drive-session',
              trackName: null,
              configName: null,
              startedAt: DateTime(2026, 12, 23, 12),
              sessionType: SessionType.freeDrive,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DriveRouteMark), findsOneWidget);
      expect(find.byType(TrackLayoutMark), findsNothing);
      expect(find.text('23\u00a0Dec\u00a02026'), findsOneWidget);
    });

    testWidgets('opening a free drive reuses the route the list drew', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      final ScriptedHttpService http = ScriptedHttpService(
        <Object?>[
          <String, Object?>{'sessions': <Object?>[]},
        ],
        routes: <String, Object?>{'/analysis/trace': driveTraceJson()},
      );
      await tester.pumpWidget(
        _host(
          http: http,
          sessions: <StoredSession>[
            storedSession(
              id: 'free-drive-session',
              trackName: null,
              configName: null,
              sessionType: SessionType.freeDrive,
              // Already opened once: the page waits for this otherwise.
              summary: const StoredSessionSummary(isDetailed: true),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Nothing answers from here on, so a route on the summary can only be
      // the one already fetched.
      final Completer<void> gate = Completer<void>();
      http.gate = gate;
      await tester.tap(find.byType(DriveRouteMark));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(
        find.descendant(
          of: find.byType(SessionSummaryScreen),
          matching: find.byType(RoadMap),
        ),
        findsOneWidget,
      );

      gate.complete();
      await tester.pumpAndSettle();
      expect(
        http.paths.where((String p) => p.endsWith('/analysis/trace')),
        hasLength(1),
      );
    });

    testWidgets('the refresh arc opens below the search field', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();
      final Rect search = tester.getRect(find.byType(RlSearchField));

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(CustomScrollView)),
      );
      for (int i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
      }

      final Rect arc = tester.getRect(
        find.descendant(
          of: find.byType(RlRefreshControl),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(arc.top, greaterThanOrEqualTo(search.bottom));
      expect(tester.getRect(find.byType(RlSearchField)), search);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the score chip is the accent until the score needs work', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      final List<RlScoreChip> chips = tester
          .widgetList<RlScoreChip>(find.byType(RlScoreChip))
          .toList();
      // Three scores, and the dash on the session the server gave up on.
      expect(chips, hasLength(4));

      Color colorFor(double score) => _scoreChipColor(
        tester,
        find.byWidgetPredicate(
          (Widget w) => w is RlScoreChip && w.score == score,
        ),
      );

      expect(colorFor(8.4), AppColors.azure);
      expect(colorFor(6.2), AppColors.azure);
      expect(colorFor(3.1), AppColors.scoreLow);
    });

    testWidgets('a low-confidence chip loses its colour, with no extra line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const Center(
            child: RlScoreChip(score: 8.4, lowConfidence: true),
          ),
        ),
      );

      expect(find.text('Low confidence'), findsNothing);
      expect(
        tester.widget<Text>(find.text('84')).semanticsLabel,
        '84, Low confidence',
      );
      expect(
        tester.widget<Text>(find.text('84')).style?.color,
        isNot(AppColors.azure),
      );
    });
  });

  group('personal best star', () {
    final Finder star = find.byWidgetPredicate(
      (Widget w) => w is Semantics && w.properties.label == 'Personal best',
    );

    testWidgets('marks the session the server flagged, even a lone one', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          sessions: <StoredSession>[
            storedSession(
              id: 'quicker',
              trackConfigId: 'config-a',
              startedAt: DateTime.utc(2026, 7, 2),
              summary: _summary(bestLapMs: 80000),
            ),
            storedSession(
              id: 'flagged',
              trackConfigId: 'config-b',
              startedAt: DateTime.utc(2026, 7),
              isPersonalBest: true,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(star, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('flagged')),
          matching: star,
        ),
        findsOneWidget,
      );
    });
  });

  group('search', () {
    testWidgets('filters the list as you type', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(RlSearchField), 'barber');
      await tester.pumpAndSettle();

      expect(find.text('Barber Motorsports Park'), findsOneWidget);
      expect(find.text('Summit Point'), findsNothing);
    });

    testWidgets('a search with no matches offers to clear the filters', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(RlSearchField), 'nürburgring');
      await tester.pumpAndSettle();

      expect(find.text('No sessions match'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('an empty catalog reads differently from an empty result', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(sessions: <StoredSession>[]));
      await tester.pumpAndSettle();

      expect(find.byType(RlEmptyState), findsOneWidget);
      expect(find.text('No sessions match'), findsNothing);
    });
  });

  group('sort and filter', () {
    testWidgets('the sheet sorts by track name', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Track name (A–Z)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      // The button wears a dot once a filter is active.
      expect(
        tester.widget<TabFilterButton>(find.byType(TabFilterButton)).active,
        isTrue,
      );
    });

    testWidgets('tapping the date sort again flips it to oldest first', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();

      // Newest first is the default, so the first tap is already a re-tap of
      // the selected row — it flips rather than doing nothing.
      await tester.tap(find.text('Newest first'));
      await tester.pumpAndSettle();

      expect(find.text('Oldest first'), findsOneWidget);
      expect(find.text('Newest first'), findsNothing);

      await tester.tap(find.text('Oldest first'));
      await tester.pumpAndSettle();
      expect(find.text('Newest first'), findsOneWidget);
    });

    testWidgets('the sheet filters by date range', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last 30 days'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      // The exact set of matching sessions depends on the real wall clock —
      // deterministic date-boundary behaviour is covered directly in
      // session_filters_test.dart via an injected `now`. Here the only claim
      // is that picking a preset actually activates a filter.
      expect(
        tester.widget<TabFilterButton>(find.byType(TabFilterButton)).active,
        isTrue,
      );
    });

    testWidgets('the sheet narrows the list to personal bests', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          sessions: <StoredSession>[
            storedSession(
              id: 'best',
              trackName: 'Barber Motorsports Park',
              startedAt: DateTime.utc(2026, 7, 2),
              isPersonalBest: true,
            ),
            storedSession(id: 'other', startedAt: DateTime.utc(2026, 7)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Personal bests'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      expect(find.text('Barber Motorsports Park'), findsOneWidget);
      expect(find.text('Summit Point'), findsNothing);
      expect(
        tester.widget<TabFilterButton>(find.byType(TabFilterButton)).active,
        isTrue,
      );
    });

    testWidgets('clearing restores the defaults', (WidgetTester tester) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TabFilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last 7 days'));
      await tester.pumpAndSettle();
      // Scoped to the sheet: narrowing to a preset can empty the list, and the
      // empty state offers a "Clear filters" action of its own, so a bare
      // find.text matches both it and the sheet's button.
      await tester.tap(
        find.descendant(
          of: find.byType(RlSheet),
          matching: find.text('Clear filters'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TabFilterButton>(find.byType(TabFilterButton)).active,
        isFalse,
      );
      expect(find.text('Summit Point'), findsOneWidget);
    });
  });

  group('navigation', () {
    testWidgets('tapping a session opens its summary', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summit Point'));
      await tester.pumpAndSettle();

      expect(find.byType(SessionSummaryScreen), findsOneWidget);
    });
  });

  group('pull to refresh', () {
    testWidgets('triggers a manual sync', (WidgetTester tester) async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'sessions': <Object?>[]}, // the automatic sync
        <String, Object?>{'sessions': <Object?>[]}, // the pull
      ]);

      await tester.pumpWidget(_host(http: http));
      await tester.pumpAndSettle();
      expect(http.paths, hasLength(1));

      await _pullToRefresh(tester);

      expect(http.paths, hasLength(2));
    });
  });

  group('pending recordings', () {
    /// A finished local recording that hasn't reached the server.
    Future<FakeRecordingStore> pendingStore({
      RecordingUploadState state = RecordingUploadState.pending,
    }) async {
      final FakeRecordingStore store = FakeRecordingStore();
      await store.startRecording(
        id: 'rec-1',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: DateTime.utc(2026, 7, 27),
      );
      await store.appendSamples('rec-1', <RecordedSample>[
        RecordedSample(
          lapNumber: 1,
          elapsedS: 1,
          lat: 39.235,
          lng: -77.968,
          recordedAt: DateTime.utc(2026, 7, 27),
        ),
      ]);
      await store.finishRecording('rec-1', DateTime.utc(2026, 7, 27, 1));
      if (state != RecordingUploadState.pending) {
        await store.setUploadState('rec-1', state);
      }
      return store;
    }

    testWidgets('show as a waiting card above the synced sessions', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(recordings: await pendingStore()));
      await tester.pumpAndSettle();

      expect(find.text('Waiting'), findsOneWidget);
      // Pinned above a session from a week earlier.
      final double pendingY = tester.getTopLeft(find.text('Waiting')).dy;
      final double syncedY = tester.getTopLeft(find.text('Summit Point')).dy;
      expect(pendingY, lessThan(syncedY));
    });

    testWidgets('a first-ever session suppresses the empty state', (
      WidgetTester tester,
    ) async {
      // The exact case this feature exists for: nothing synced yet, one
      // session just recorded. "No sessions recorded" would be a lie.
      await tester.pumpWidget(
        _host(sessions: <StoredSession>[], recordings: await pendingStore()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RlEmptyState), findsNothing);
      expect(find.text('Waiting'), findsOneWidget);
    });

    testWidgets('an uploaded-but-unsynced recording reads as processing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          recordings: await pendingStore(state: RecordingUploadState.uploaded),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Processing'), findsOneWidget);
    });

    testWidgets('a session still being driven is not listed', (
      WidgetTester tester,
    ) async {
      final FakeRecordingStore store = FakeRecordingStore();
      await store.startRecording(
        id: 'rec-live',
        trackConfigId: 'summit-point-club',
        sessionType: SessionType.circuit,
        startedAt: DateTime.utc(2026, 7, 27),
      );

      await tester.pumpWidget(_host(recordings: store));
      await tester.pumpAndSettle();

      // The driver is looking at the stopwatch, not this list.
      expect(find.text('Waiting'), findsNothing);
    });

    testWidgets('tapping one opens the sheet rather than a summary', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(recordings: await pendingStore()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Waiting'));
      await tester.pumpAndSettle();

      expect(find.byType(RlSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RlSheet),
          matching: find.text('Not uploaded yet'),
        ),
        findsOneWidget,
      );
      expect(find.byType(SessionSummaryScreen), findsNothing);
    });

    testWidgets('only a rejected one offers retry and discard', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(recordings: await pendingStore()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Waiting'));
      await tester.pumpAndSettle();

      // Merely waiting: it will sort itself out, so offering Discard here
      // would invite throwing away a real drive for no reason.
      expect(find.text('Discard'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _host(
          recordings: await pendingStore(state: RecordingUploadState.failed),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not uploaded'));
      await tester.pumpAndSettle();

      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
    });

    testWidgets('discarding asks first, and cancel keeps the recording', (
      WidgetTester tester,
    ) async {
      final FakeRecordingStore store = await pendingStore(
        state: RecordingUploadState.failed,
      );
      await tester.pumpWidget(_host(recordings: store));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not uploaded'));
      await tester.pumpAndSettle();

      // The sheet's own Discard opens a confirm, which repeats the label, so
      // the second tap is scoped to the top sheet.
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this session?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await store.recordingById('rec-1'), isNotNull);

      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(RlSheet).last,
          matching: find.text('Discard'),
        ),
      );
      await tester.pumpAndSettle();
      expect(await store.recordingById('rec-1'), isNull);
    });
  });

  group('swipe to delete', () {
    Future<void> swipe(WidgetTester tester, {Object? answer}) async {
      await tester.pumpWidget(
        _host(
          http: ScriptedHttpService(
            <Object?>[
              <String, Object?>{'sessions': <Object?>[]},
            ],
            routes: <String, Object?>{'/sessions/summit-session': answer},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Summit Point'), const Offset(-500, 0));
      await tester.pumpAndSettle();
    }

    testWidgets('asks first, with the card back behind the sheet', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await swipe(tester);
      expect(find.byType(RlSheet), findsOneWidget);
      expect(
        tester.getRect(find.text('Summit Point')).left,
        greaterThanOrEqualTo(0),
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(RlSheet), findsNothing);
      expect(find.text('Summit Point'), findsOneWidget);
    });

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(
        find.descendant(
          of: find.byType(RlSheet),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a delete that fails keeps the card and says so', (
      WidgetTester tester,
    ) async {
      _tall(tester);
      await swipe(tester, answer: const NetworkFailure());
      await confirm(tester);

      expect(
        tester.getRect(find.text('Summit Point')).left,
        greaterThanOrEqualTo(0),
      );
      expect(find.byType(RlNotice), findsOneWidget);
    });

    testWidgets('the sheet names the session', (WidgetTester tester) async {
      _tall(tester);
      await swipe(tester);

      expect(find.textContaining("can't be undone"), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^Summit Point · \d+ \w+ \d{4} · ')),
        findsOneWidget,
      );
    });

    testWidgets('confirming takes the row away', (WidgetTester tester) async {
      _tall(tester);
      await swipe(tester);
      await confirm(tester);

      expect(find.text('Summit Point'), findsNothing);
      expect(find.text('Barber Motorsports Park'), findsOneWidget);
    });
  });

  group('the title and search', () {
    testWidgets('search returns on a short upward swipe after scrolling down', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          sessions: <StoredSession>[
            for (int i = 0; i < 40; i++)
              storedSession(id: 's-$i', trackName: 'Circuit $i'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.byType(RlSearchField), findsNothing);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 24));
      await tester.pumpAndSettle();
      expect(find.byType(RlSearchField), findsOneWidget);
    });
  });
}
