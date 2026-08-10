import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/lap_timer/presentation/stopwatch_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/screen/screen_providers.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_recording_store.dart';
import '../support/fake_screen_wake_service.dart';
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

Widget _host(StreamController<PositionFix> fixes, {bool pushed = false}) {
  return ProviderScope(
    overrides: <Override>[
      recordingStoreProvider.overrideWithValue(FakeRecordingStore()),
      // No RaceBox remembered, so the recorder chooses the phone.
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(fixes: fixes.stream),
      ),
      screenWakeServiceProvider.overrideWithValue(FakeScreenWakeService()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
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
                        builder: (_) => const StopwatchScreen(setup: setup),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            )
          : const StopwatchScreen(setup: setup),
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

void main() {
  late StreamController<PositionFix> fixes;

  setUp(() {
    fixes = StreamController<PositionFix>.broadcast();
  });

  tearDown(() async {
    await fixes.close();
  });

  testWidgets('opens on the out lap, with a pill for the fix that has not '
      'landed yet', (WidgetTester tester) async {
    // The screen no longer opens on "Waiting for GPS…". The pre-flight check
    // will not release the start button until fixes are arriving, so a session
    // that has just opened is a session on a live receiver — and the out lap is
    // what the driver is genuinely doing. The pill carries the caveat.
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    expect(find.textContaining('Out lap'), findsOneWidget);
    expect(find.text('GPS…'), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StopwatchScreen)),
    );
    expect(
      container.read(sessionRecorderProvider).phase,
      LapTimerPhase.awaitingFix,
    );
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

    // Before any completed lap the delta is unset, so the readout, the last
    // lap and the best lap all show the placeholder — three dashes.
    expect(find.text('—'), findsNWidgets(3));

    final Size screen = tester.getSize(find.byType(MaterialApp));
    await tester.tapAt(Offset(screen.width / 2, screen.height * 0.3));
    await _settle(tester);

    // Switched to the lap's own elapsed time, which is never a dash — only
    // the other two stat tiles are now.
    expect(find.text('—'), findsNWidgets(2));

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

    // Off the delta and onto the lap's own clock, which is the readout that
    // counts.
    final Size screen = tester.getSize(find.byType(MaterialApp));
    await tester.tapAt(Offset(screen.width / 2, screen.height * 0.4));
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

  testWidgets('the fill still answers the comparison on the lap clock', (
    WidgetTester tester,
  ) async {
    // The colour and the digits answer different questions, so swapping the
    // digits must not silence the colour — a driver reads the fill without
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
    // A first completed lap is a session best, and the fill says so.
    expect(container.read(sessionRecorderProvider).bestLap, isNotNull);

    final Size screen = tester.getSize(find.byType(MaterialApp));
    await tester.tapAt(Offset(screen.width / 2, screen.height * 0.4));
    // Past the end of the crossfade, so the fill is the tone rather than a
    // point on the way to it.
    await tester.pump(const Duration(milliseconds: 400));

    final Container fill = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(AnimatedContainer),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (fill.decoration! as BoxDecoration).color,
      AppPalette.light().timerBest,
    );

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

  testWidgets('End asks for confirmation; cancelling keeps the session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    await tester.tap(find.text('End'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RlSheet), findsOneWidget);

    await tester.tap(find.text('Cancel'));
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

    await tester.tap(find.text('End'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('End session'));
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

    await tester.tap(find.text('End'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('End session'));
    // Deliberately no settle: press End again while the teardown is still in
    // flight, which is what a driver does when the first press looks ignored.
    await tester.pump();
    if (find.text('End').evaluate().isNotEmpty) {
      await tester.tap(find.text('End'), warnIfMissed: false);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    // One pop, not two. A second would have taken the host route with it.
    expect(find.byType(StopwatchScreen), findsNothing);
    expect(find.text('Open'), findsOneWidget);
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
}
