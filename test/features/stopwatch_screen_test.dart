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

Widget _host(StreamController<PositionFix> fixes) {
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
      home: const StopwatchScreen(setup: setup),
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

  testWidgets('shows the waiting caption before any fix arrives', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(fixes));
    await _settle(tester);

    expect(find.text('Waiting for GPS…'), findsOneWidget);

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

  // Confirming End isn't exercised end-to-end here: `_confirmEnd` awaits
  // `stop()` inside its own tap callback, which cancels a subscription to
  // this test's live `StreamController` — and under `testWidgets` that
  // specific combination never resolves no matter how many frames follow,
  // since there's no way to `runAsync` a callback the widget itself invokes.
  // The pieces are covered separately: the sheet opens and its confirm
  // button really does resolve to `true` (proven while diagnosing this),
  // cancelling it is covered above, and `stop()`'s own correctness is
  // `session_recorder_test.dart`'s job.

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
