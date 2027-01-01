import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/lap_timer/presentation/session_saved_screen.dart';
import 'package:orion/features/lap_timer/presentation/stopwatch_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/lap_outline.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/services/screen/screen_providers.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_screen_wake_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

/// The gate the synthetic car drives through, on the prime meridian — same
/// shape as `session_recorder_test.dart`'s, but timestamped against a fresh
/// `DateTime.now()` each test since [StopwatchScreen] starts the recorder
/// with the real clock, not an injectable one.
const GeoSegment gate = GeoSegment(
  a: GeoPoint(latitude: -0.002, longitude: 0),
  b: GeoPoint(latitude: 0.002, longitude: 0),
);

const LapTimerSetup setup = LapTimerSetup(
  trackConfigId: 'summit-club',
  startLine: gate,
);

PositionFix _fixAt(
  DateTime origin, {
  required double lng,
  required double seconds,
  double lat = 0,
  double speedMph = 80,
}) {
  return PositionFix(
    position: GeoPoint(latitude: lat, longitude: lng),
    timestamp: origin.add(Duration(microseconds: (seconds * 1e6).round())),
    speedMph: speedMph,
    accuracyM: 4,
    heading: 90,
  );
}

/// A pass through the gate at exactly [crossesAt] seconds after [origin].
/// See `session_recorder_test.dart` for why the fixes are shaped this way.
List<PositionFix> _passAt(DateTime origin, double crossesAt) {
  return <PositionFix>[
    _fixAt(origin, lng: -0.001, seconds: crossesAt - 1),
    _fixAt(origin, lng: 0.001, seconds: crossesAt + 1),
    _fixAt(origin, lng: 0.003, lat: -0.005, seconds: crossesAt + 4),
    _fixAt(origin, lng: -0.003, lat: -0.005, seconds: crossesAt + 8),
  ];
}

/// A closed session on this configuration, so the screen has an all-time best
/// to offer.
StoredSession _past(int bestLapMs, {bool best = false}) => StoredSession(
  id: 'past-$bestLapMs',
  userId: 'user-1',
  trackConfigId: setup.trackConfigId,
  isPersonalBest: best,
  summary: StoredSessionSummary(bestLapMs: bestLapMs),
);

/// The circuit the synthetic car drives, so there is an outline to fill in.
final StoredTrack _loop = storedTrack(
  id: 'summit',
  name: 'Summit Point',
  configs: <StoredTrackConfig>[
    const StoredTrackConfig(
      id: 'summit-club',
      trackId: 'summit',
      name: 'Club',
      isDefault: true,
      official: true,
      startLine: '[-0.002,0,0.002,0]',
      corners: '[[0,-0.003],[0,0.003],[-0.005,0.003],[-0.005,-0.003]]',
    ),
  ],
);

Widget _host(
  StreamController<PositionFix> fixes, {
  bool pushed = false,
  List<StoredSession> history = const <StoredSession>[],
  LapTimerSetup running = setup,
  List<StoredTrack> tracks = const <StoredTrack>[],
  GeoPoint? remembered,
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: <Override>[
      recordingStoreProvider.overrideWithValue(FakeRecordingStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(history)),
      // The saved screen names the track the session was on.
      trackStoreProvider.overrideWithValue(FakeTrackStore(tracks)),
      // No RaceBox remembered, so the recorder chooses the phone.
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(fixes: fixes.stream)..remembered = remembered,
      ),
      screenWakeServiceProvider.overrideWithValue(FakeScreenWakeService()),
      roadMapTileSourceProvider.overrideWith(
        (Ref ref, Brightness brightness) => FakeMapTileSource(),
      ),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      // Pushed rather than `home` when a test needs the pop to have somewhere
      // to land — `home` alone cannot be popped, which is the whole point of
      // the `canPop` guard.
      home: pushed
          ? Scaffold(
              body: Builder(
                builder: (BuildContext context) => Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StopwatchScreen(setup: running),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            )
          : StopwatchScreen(setup: running),
    ),
  );
}

/// A fixed number of short pumps rather than `pumpAndSettle` — the screen's
/// own `Ticker` reschedules a frame every tick and never settles, which
/// `pumpAndSettle` would spin on forever.
Future<void> _settle(WidgetTester tester, [int frames = 3]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Stops the recorder directly, bypassing the End button.
///
/// `stop()` cancels the location subscription and chains through several
/// awaits; under `testWidgets` a bare `await` on that outside an active pump
/// never resolves, regardless of what backs the recording store. `runAsync`
/// drops into the real zone for the call, then a settle catches the widget up.
Future<void> _stopRecorder(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.runAsync(
    () => container.read(sessionRecorderProvider.notifier).stop(),
  );
  await _settle(tester);
}

/// The fill of the whole screen — the verdict, read by what is behind the
/// number rather than the number itself.
Color _fill(WidgetTester tester) {
  final AnimatedContainer container = tester.widget<AnimatedContainer>(
    find.byType(AnimatedContainer).first,
  );
  return (container.decoration! as BoxDecoration).color!;
}

/// The middle of the screen, by what it is showing.
final Finder _gap = find.bySemanticsLabel(RegExp('^Gap to best lap'));
final Finder _lapClock = find.bySemanticsLabel(RegExp('^Current lap'));

/// Out of the out lap, which is when the lap times appear.
Future<void> _startLap(
  WidgetTester tester,
  StreamController<PositionFix> fixes,
) async {
  for (final PositionFix fix in _passAt(DateTime.now().toUtc(), 3)) {
    fixes.add(fix);
    await _settle(tester, 1);
  }
  await _settle(tester);
}

void main() {
  late StreamController<PositionFix> fixes;

  setUp(() {
    fixes = StreamController<PositionFix>.broadcast();
  });

  tearDown(() async {
    await fixes.close();
  });

  testWidgets('says it is waiting for GPS until the first fix lands', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    expect(find.text('Waiting for GPS…'), findsOneWidget);
    expect(_fill(tester), AppPalette.light().timerNeutral);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    expect(
      container.read(sessionRecorderProvider).phase,
      LapTimerPhase.awaitingFix,
    );
  });

  testWidgets('waits on carbon in the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(_host(fixes, theme: AppTheme.dark()));
    await _settle(tester);
    expect(_fill(tester), AppPalette.carbon().timerNeutral);
  });

  testWidgets('starts lap 1 once the car crosses the line', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final DateTime origin = DateTime.now().toUtc();
    for (final PositionFix fix in _passAt(origin, 3)) {
      fixes.add(fix);
      await _settle(tester, 1);
    }
    await _settle(tester);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    final LapTimerState state = container.read(sessionRecorderProvider);
    expect(state.phase, LapTimerPhase.running);
    expect(state.currentLapNumber, 1);
    expect(find.text('Lap 1'), findsOneWidget);
    expect(find.text('Out lap'), findsNothing);

    await _stopRecorder(tester, container);
  });

  testWidgets('tapping the readout toggles between delta and lap time', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final DateTime origin = DateTime.now().toUtc();
    for (final PositionFix fix in _passAt(origin, 3)) {
      fixes.add(fix);
      await _settle(tester, 1);
    }
    await _settle(tester);

    // Before any completed lap there is no gap, so the readout is the lap's own
    // time. The prediction, the last lap and the best lap have nothing yet.
    expect(_gap, findsOneWidget);
    // The label names what is shown, and offers no tap that changes nothing.
    expect(find.text('Current lap'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz_rounded), findsNothing);
    expect(find.text('Predicted'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));

    await tester.tap(_gap);
    await _settle(tester);
    expect(_lapClock, findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('the lap clock is read to hundredths, not thousandths', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final DateTime origin = DateTime.now().toUtc();
    for (final PositionFix fix in _passAt(origin, 3)) {
      fixes.add(fix);
      await _settle(tester, 1);
    }
    await _settle(tester);

    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is Text &&
            widget.data != null &&
            RegExp(r'^\d+(:\d\d)?\.\d\d$').hasMatch(widget.data!),
      ),
      findsWidgets,
    );

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('crossing the line holds the finished lap, then returns to the '
      'gap', (WidgetTester tester) async {
    // Landscape, with the best badge up: the least height the lap number has
    // to share.
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);
    expect(find.textContaining(RegExp(r'^Lap \d')), findsNothing);

    final DateTime origin = DateTime.now().toUtc();
    Future<void> cross(double at) async {
      for (final PositionFix fix in _passAt(origin, at)) {
        fixes.add(fix);
        await _settle(tester, 1);
      }
      // Past the crossfade.
      await tester.pump(const Duration(milliseconds: 400));
    }

    // Out of the out lap: nothing has been finished.
    await cross(3);
    expect(find.text('Lap 1'), findsOneWidget);
    expect(find.text('Session best'), findsNothing);

    // A 40 s lap, the first and so the best. Its time is the readout, the
    // last lap tile and the best lap tile.
    await cross(43);
    expect(find.text('Lap 1'), findsOneWidget);
    expect(find.text('Session best'), findsOneWidget);
    expect(find.text('40.00'), findsNWidgets(3));
    expect(_fill(tester), AppPalette.carbon().timerBest);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lap 2'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^[+−]\d+\.\d\d$')), findsOneWidget);
    expect(find.text('40.00'), findsNWidgets(2));

    // Two seconds slower: held in the slower colour, not purple.
    await cross(85);
    expect(find.text('Lap 2'), findsOneWidget);
    expect(find.text('42.00'), findsNWidgets(2));
    expect(find.text('Session best'), findsNothing);
    expect(_fill(tester), AppPalette.carbon().timerBehind);

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('shows the predicted lap once there is a lap to go by', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    // A 40 s lap round a square, a fix a second, then half of another.
    final DateTime origin = DateTime.now().toUtc();
    for (int second = 0; second <= 63; second++) {
      final double side = ((second - 3) % 40) / 10;
      final double along = (side % 1) * 0.004;
      final (double lat, double lng) = switch (side.floor()) {
        0 => (0.0, along),
        1 => (-along, 0.004),
        2 => (-0.004, 0.004 - along),
        _ => (-0.004 + along, 0.0),
      };
      fixes.add(
        // Half a fix past the gate, so every lap crosses it cleanly.
        _fixAt(origin, lat: lat, lng: lng - 0.0002, seconds: second.toDouble()),
      );
      await _settle(tester, 1);
    }
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Lap 2'), findsOneWidget);
    expect(find.text('40.0'), findsOneWidget);

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('the readout keeps its verdict colour on the lap clock', (
    WidgetTester tester,
  ) async {
    // The colour and the digits answer different questions, so swapping the
    // digits must not silence the colour — a driver reads the tone without
    // looking, whichever readout they left on screen.
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final DateTime origin = DateTime.now().toUtc();
    for (final double crossing in <double>[3, 43]) {
      for (final PositionFix fix in _passAt(origin, crossing)) {
        fixes.add(fix);
        await _settle(tester, 1);
      }
    }
    await _settle(tester);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    final LapTimerState state = container.read(sessionRecorderProvider);
    expect(state.bestLap, isNotNull);
    expect(state.lastLap, state.bestLap);

    // Past the finished lap's hold, and the crossfade out of it.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    final Color before = _fill(tester);
    expect(find.text('Gap to best lap'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);
    await tester.tap(_gap);
    // Past the end of the crossfade, so nothing read here is a point on the
    // way to somewhere else.
    await tester.pump(const Duration(milliseconds: 400));

    expect(_lapClock, findsOneWidget);
    expect(_fill(tester), before);

    await _stopRecorder(tester, container);
  });

  testWidgets('lays out without overflow in portrait and in landscape', (
    WidgetTester tester,
  ) async {
    for (final Size size in <Size>[
      const Size(390, 844),
      const Size(844, 390),
      // A small phone, where the readout has least to work with.
      const Size(320, 568),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(fixes));
      await _settle(tester);

      final DateTime origin = DateTime.now().toUtc();
      for (final PositionFix fix in _passAt(origin, 3)) {
        fixes.add(fix);
        await _settle(tester, 1);
      }
      await _settle(tester);

      expect(tester.takeException(), isNull, reason: 'at $size');

      await _stopRecorder(
        tester,
        ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('fills the outline in as the lap goes round', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes, tracks: <StoredTrack>[_loop]));
    await _settle(tester);
    await _startLap(tester, fixes);

    final LapOutline outline = tester.widget<LapOutline>(
      find.byType(LapOutline),
    );
    expect(outline.isTiming, isTrue);
    expect(outline.progress.shares.at, isNotNull);
    expect(outline.progress.shares.travelled, greaterThan(0));

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('a new session best flashes purple', (WidgetTester tester) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final DateTime origin = DateTime.now().toUtc();
    for (final double crossing in <double>[3, 43]) {
      for (final PositionFix fix in _passAt(origin, crossing)) {
        fixes.add(fix);
        await _settle(tester, 1);
      }
    }
    // Past the crossfade, so the tone is the tone rather than a point on the
    // way to it.
    await tester.pump(const Duration(milliseconds: 400));

    // The lap just completed is the session's first, and therefore its best.
    expect(_fill(tester), AppPalette.carbon().timerBest);
    expect(find.text('Session best'), findsOneWidget);

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('the best tile swaps the session best for the all-time best', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        fixes,
        history: <StoredSession>[_past(94_120), _past(92_480, best: true)],
      ),
    );
    await _settle(tester);

    await _startLap(tester, fixes);

    // Nothing set this session yet, so the tile is showing a dash for it.
    expect(find.text('Best lap'), findsOneWidget);

    await tester.tap(find.text('Best lap'));
    await _settle(tester);

    // The session the server flagged.
    expect(find.text('Personal best'), findsOneWidget);
    expect(find.text('1:32.48'), findsOneWidget);

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('a landscape cutout is kept clear, but the fill still reaches '
      'the glass', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 44, right: 44);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    await _startLap(tester, fixes);

    // The controls stay out of the cutout...
    expect(tester.getTopLeft(find.text('Last lap')).dx, greaterThan(44));
    // ...but the colour that says "you are up" has to be the screen rather
    // than a panel on it.
    expect(tester.getSize(find.byType(AnimatedContainer).first).width, 844);

    await _stopRecorder(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
    );
  });

  testWidgets('End asks for confirmation; cancelling keeps the session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    await tester.tap(find.text('End session').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RlSheet), findsOneWidget);

    await tester.tap(find.text('Keep driving'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RlSheet), findsNothing);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    expect(
      container.read(sessionRecorderProvider).phase,
      isNot(LapTimerPhase.finished),
    );

    await _stopRecorder(tester, container);
  });

  // Confirming End used to be untestable end-to-end: `_confirmEnd` awaits
  // `stop()` from inside its own tap callback, and `stop()` awaited the
  // cancellation of a subscription to this test's live `StreamController`,
  // which under `testWidgets` never resolved. That was not a testing quirk —
  // it was the bug. On a phone the same await hung on a RaceBox still inside
  // its connect, so End did nothing, and pressing it again queued a second
  // teardown whose pop found no route left. `stop()` now releases the source
  // without waiting on it, and the flow can be driven the way a driver drives
  // it.

  testWidgets('End closes the screen even with no fix ever received', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes, pushed: true));
    await _settle(tester);

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    expect(find.byType(StopwatchScreen), findsOneWidget);
    // No fix has arrived and none ever will — the state the hang happened in.
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    expect(
      container.read(sessionRecorderProvider).phase,
      LapTimerPhase.awaitingFix,
    );

    await tester.tap(find.text('End session').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('End session').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    expect(find.byType(StopwatchScreen), findsNothing);
  });

  testWidgets('a second End while the first is finishing is ignored', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes, pushed: true));
    await _settle(tester);

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    await tester.tap(find.text('End session').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('End session').last);
    // Deliberately no settle: press End again while the teardown is still in
    // flight, which is what a driver does when the first press looks ignored.
    await tester.pump();
    if (find.text('End session').evaluate().isNotEmpty) {
      await tester.tap(find.text('End session').first, warnIfMissed: false);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    // One pop, not two. A second would have taken the host route with it.
    expect(find.byType(StopwatchScreen), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  group('hands over to the saved screen', () {
    const LapTimerSetup bounded = LapTimerSetup(
      trackConfigId: 'summit-club',
      startLine: gate,
      bounds: GeoBounds(south: -0.01, north: 0.01, west: -0.01, east: 0.01),
    );

    Future<ProviderContainer> open(
      WidgetTester tester,
      LapTimerSetup running,
    ) async {
      await tester.pumpWidget(_host(fixes, pushed: true, running: running));
      await _settle(tester);
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      return ProviderScope.containerOf(
        tester.element(find.byType(StopwatchScreen)),
      );
    }

    Future<void> drive(WidgetTester tester, List<PositionFix> route) async {
      for (final PositionFix fix in route) {
        fixes.add(fix);
        await _settle(tester, 1);
      }
      await _settle(tester);
    }

    Future<void> confirmEnd(WidgetTester tester) async {
      await tester.tap(find.text('End session').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('End session').last);
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);
    }

    testWidgets('after Stop, and Done goes back to the timer', (
      WidgetTester tester,
    ) async {
      await open(tester, setup);
      final DateTime origin = DateTime.now().toUtc();
      await drive(tester, _passAt(origin, 3));
      await drive(tester, _passAt(origin, 50));
      await confirmEnd(tester);

      expect(find.text('Too short to save'), findsNothing);
      expect(find.byType(StopwatchScreen), findsNothing);
      expect(find.byType(SessionSavedScreen), findsOneWidget);
      expect(find.text('Ended when you left the track.'), findsNothing);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    });

    for (final (LapTimerSetup running, String name)
        in <(LapTimerSetup, String)>[
          (setup, 'circuit session'),
          (
            const LapTimerSetup.untimed(sessionType: SessionType.freeDrive),
            'free drive',
          ),
        ]) {
      testWidgets('asks first about a short $name, and Discard deletes it', (
        WidgetTester tester,
      ) async {
        final ProviderContainer container = await open(tester, running);
        final RecordingStore store = container.read(recordingStoreProvider);
        final String id = container.read(sessionRecorderProvider).recordingId!;
        await drive(tester, _passAt(DateTime.now().toUtc(), 3));
        await confirmEnd(tester);

        expect(find.text('Too short to save'), findsOneWidget);
        expect(
          (await store.recordingById(id))?.uploadState,
          RecordingUploadState.recording,
          reason: 'nothing may upload it before the driver answers',
        );

        // Neither a tap outside nor the back gesture answers for the driver.
        await tester.tapAt(const Offset(10, 10));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Too short to save'), findsOneWidget);

        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(await store.recordingById(id), isNull);
        expect(find.byType(SessionSavedScreen), findsNothing);
        expect(find.text('Open'), findsOneWidget);
        expect(
          container.read(sessionRecorderProvider).phase,
          LapTimerPhase.idle,
        );
      });
    }

    testWidgets('Save anyway keeps a short session', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await open(tester, setup);
      final String id = container.read(sessionRecorderProvider).recordingId!;
      await drive(tester, _passAt(DateTime.now().toUtc(), 3));
      await confirmEnd(tester);

      await tester.tap(find.text('Save anyway'));
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);
      expect(find.byType(StopwatchScreen), findsNothing);
      expect(find.byType(SessionSavedScreen), findsOneWidget);
      expect(
        (await container.read(recordingStoreProvider).recordingById(id))
            ?.uploadState,
        RecordingUploadState.pending,
      );
    });

    testWidgets('as a free drive when the line was never crossed', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await open(tester, setup);
      final String id = container.read(sessionRecorderProvider).recordingId!;
      final DateTime origin = DateTime.now().toUtc();
      // West of the line the whole way, for long and far enough to keep.
      await drive(tester, <PositionFix>[
        for (int i = 0; i < 8; i++)
          _fixAt(
            origin,
            lng: -0.02,
            lat: i * 0.0005,
            seconds: 1 + i * 5,
            speedMph: 25,
          ),
      ]);

      await tester.tap(find.text('End session').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining("haven't crossed the start line"), findsOne);
      await tester.tap(find.text('End session').last);
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);

      expect(find.byType(SessionSavedScreen), findsOneWidget);
      expect(find.textContaining('Saved as a free drive'), findsOneWidget);
      final RecordedSession? saved = await container
          .read(recordingStoreProvider)
          .recordingById(id);
      expect(saved?.sessionType, SessionType.freeDrive);
      expect(saved?.uploadState, RecordingUploadState.pending);
    });

    testWidgets('when the car leaves, even under the End sheet', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await open(tester, bounded);
      final String recordingId = container
          .read(sessionRecorderProvider)
          .recordingId!;
      final DateTime origin = DateTime.now().toUtc();
      await drive(tester, _passAt(origin, 3));
      await tester.tap(find.text('End session').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await drive(tester, <PositionFix>[
        _fixAt(origin, lng: 1, seconds: 20),
        _fixAt(origin, lng: 1, seconds: 120),
      ]);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);

      expect(find.byType(StopwatchScreen), findsNothing);
      expect(find.byType(RlSheet), findsNothing);
      expect(find.text('Ended when you left the track.'), findsOneWidget);
      // Closed before the hand-over, or the upload would find nothing to send.
      final RecordedSession? saved = await container
          .read(recordingStoreProvider)
          .recordingById(recordingId);
      expect(saved?.uploadState, RecordingUploadState.pending);
    });

    Future<DateTime> park(WidgetTester tester) async {
      final DateTime origin = DateTime.now().toUtc();
      await drive(tester, _passAt(origin, 3));
      await drive(tester, <PositionFix>[
        for (final double seconds in <double>[20, 50])
          _fixAt(
            origin,
            lng: -0.003,
            lat: -0.005,
            seconds: seconds,
            speedMph: 0,
          ),
      ]);
      await tester.pump(const Duration(milliseconds: 400));
      return origin;
    }

    testWidgets('parking opens the End sheet, and driving off closes it', (
      WidgetTester tester,
    ) async {
      await open(tester, setup);
      final DateTime origin = await park(tester);
      expect(find.byType(RlSheet), findsOneWidget);
      expect(find.text('Ending in 2:00'), findsOneWidget);
      expect(find.text('Drive off to keep going.'), findsOneWidget);

      // It counts down by the phone's clock, which a test's pumps don't move.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ending in 2:00'), findsNothing);
      expect(find.textContaining('Ending in 1:5'), findsOneWidget);

      await drive(tester, <PositionFix>[
        _fixAt(origin, lng: -0.002, lat: -0.005, seconds: 60),
      ]);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);
      expect(find.byType(RlSheet), findsNothing);
      expect(find.byType(StopwatchScreen), findsOneWidget);
    });

    testWidgets('Keep driving closes the parked sheet for good', (
      WidgetTester tester,
    ) async {
      await open(tester, setup);
      final DateTime origin = await park(tester);
      await tester.tap(find.text('Keep driving'));
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);

      await drive(tester, <PositionFix>[
        _fixAt(origin, lng: -0.003, lat: -0.005, seconds: 400, speedMph: 0),
      ]);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(RlSheet), findsNothing);
      expect(find.byType(StopwatchScreen), findsOneWidget);
    });

    testWidgets('a parked car nobody answers for ends and saves', (
      WidgetTester tester,
    ) async {
      await open(tester, setup);
      final DateTime origin = await park(tester);
      await drive(tester, <PositionFix>[
        _fixAt(origin, lng: -0.003, lat: -0.005, seconds: 171, speedMph: 0),
      ]);
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);
      expect(find.byType(RlSheet), findsNothing);
      expect(find.byType(StopwatchScreen), findsNothing);
      expect(find.text('Ended after you parked.'), findsOneWidget);
    });
  });

  testWidgets('holds the screen awake while the stopwatch is mounted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    final FakeScreenWakeService wake =
        container.read(screenWakeServiceProvider) as FakeScreenWakeService;
    expect(wake.isHeld, isTrue);

    await _stopRecorder(tester, container);
  });

  group('an untimed session', () {
    const LapTimerSetup freeDrive = LapTimerSetup.untimed(
      sessionType: SessionType.freeDrive,
    );

    testWidgets('shows the clock, distance and speed, and no lap times', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(fixes, running: freeDrive));
      await _settle(tester);

      final AppStrings strings = AppStrings.of(
        tester.element(find.byType(StopwatchScreen)),
      );

      final DateTime origin = DateTime.now().toUtc();
      // A mile and a bit, straight down the road.
      for (int i = 0; i <= 10; i++) {
        fixes.add(_fixAt(origin, lng: 0.0016 * i, seconds: 8.0 * i));
        await _settle(tester, 1);
      }
      await _settle(tester);
      expect(find.text('1.1'), findsOneWidget);
      expect(find.text('mi'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('mph'), findsOneWidget);
      // The map says whose it is.
      expect(find.text('© OpenStreetMap'), findsOneWidget);

      // There is no last lap and no best lap to be missing.
      expect(find.text(strings.stopwatchLastLap), findsNothing);
      expect(find.text(strings.stopwatchBestLap), findsNothing);

      await _stopRecorder(
        tester,
        ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
      );
    });

    testWidgets('says when there is no GPS, and stops once there is', (
      WidgetTester tester,
    ) async {
      final StreamController<PositionFix> fixes =
          StreamController<PositionFix>.broadcast();
      addTearDown(fixes.close);
      await tester.pumpWidget(_host(fixes, running: freeDrive));
      await _settle(tester);
      expect(find.text('Waiting for GPS…'), findsOneWidget);

      fixes.add(_fixAt(DateTime.now().toUtc(), lng: 0, seconds: 1));
      await _settle(tester);
      expect(find.text('Waiting for GPS…'), findsNothing);
    });

    testWidgets('opens the map where the phone last was, before any GPS', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          fixes,
          running: freeDrive,
          remembered: const GeoPoint(latitude: 39.7, longitude: -105.2),
        ),
      );
      await _settle(tester);
      expect(find.text('Waiting for GPS…'), findsOneWidget);
      expect(tester.widget<RoadMap>(find.byType(RoadMap)).isLastKnown, isTrue);
      expect(find.text('© OpenStreetMap'), findsOneWidget);

      fixes.add(_fixAt(DateTime.now().toUtc(), lng: 0, seconds: 1));
      await _settle(tester);
      final RoadMap map = tester.widget<RoadMap>(find.byType(RoadMap));
      expect(map.isLastKnown, isFalse);
      expect(map.position?.longitude, 0);
    });

    testWidgets('the map stays on the car until it is dragged, and a button '
        'goes back', (WidgetTester tester) async {
      await tester.pumpWidget(_host(fixes, running: freeDrive));
      await _settle(tester);
      final DateTime origin = DateTime.now().toUtc();
      double second = 0;
      Future<void> driveTo(double lng) async {
        fixes.add(_fixAt(origin, lng: lng, seconds: second += 10));
        await _settle(tester);
      }

      MapCamera camera() {
        final RlMap map = tester.widget<RlMap>(find.byType(RlMap));
        final CustomPaint drawn = tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(RlMap),
                matching: find.byType(CustomPaint),
              ),
            )
            .firstWhere(
              (CustomPaint c) => '${c.painter.runtimeType}' == '_DrivePainter',
            );
        expect(map.interactive, isTrue);
        return (drawn.painter! as dynamic).camera as MapCamera;
      }

      Offset car(double lng) =>
          camera().toScreen(GeoPoint(latitude: 0, longitude: lng));

      await driveTo(0);
      final Offset held = car(0);
      // In the middle of what the panel leaves, not of the screen.
      final Size screen = tester.getSize(find.byType(RoadMap));
      expect(
        screen.width > screen.height
            ? held.dx < screen.width / 2
            : held.dy < screen.height / 2,
        isTrue,
      );
      final double zoom = camera().zoom;
      await driveTo(0.05);
      expect((car(0.05) - held).distance, lessThan(1));
      expect(camera().zoom, closeTo(zoom, 1e-6));

      final Finder back = find.bySemanticsLabel('Back to the car');
      expect(back, findsNothing);
      await tester.dragFrom(held, const Offset(-90, 60));
      await _settle(tester);
      expect(back, findsOneWidget);
      final Offset ground = car(0.05);
      expect((ground - held).distance, greaterThan(50));

      // Driving on doesn't take the map back from the driver.
      await driveTo(0.06);
      expect((car(0.05) - ground).distance, lessThan(1));

      await tester.tap(back);
      await _settle(tester, 30);
      expect((car(0.06) - held).distance, lessThan(1));
      expect(back, findsNothing);

      await _stopRecorder(
        tester,
        ProviderScope.containerOf(tester.element(find.byType(StopwatchScreen))),
      );
    });

    for (final (ThemeData theme, AppPalette palette)
        in <(ThemeData, AppPalette)>[
          (AppTheme.light(), AppPalette.light()),
          (AppTheme.dark(), AppPalette.dark()),
        ]) {
      testWidgets('follows the ${palette.brightness.name} theme', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(fixes, running: freeDrive, theme: theme));
        await _settle(tester);
        final BuildContext map = tester.element(find.byType(RoadMap));
        expect(map.palette.mapLand, palette.mapLand);
        expect(map.palette.canvas, palette.canvas);
      });
    }

    testWidgets('crossing a line changes nothing on screen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(fixes, running: freeDrive));
      await _settle(tester);

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(StopwatchScreen)),
      );
      final DateTime origin = container
          .read(sessionRecorderProvider)
          .sessionStartedAt!;

      for (final PositionFix fix in _passAt(origin, 5)) {
        fixes.add(fix);
        await _settle(tester);
      }

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.armed);
      expect(state.currentLapNumber, 0);

      await _stopRecorder(tester, container);
    });
  });
}
