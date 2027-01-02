import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/app.dart';
import 'package:orion/core/config/app_config.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/core/units/measurement_labels.dart';
import 'package:orion/features/lap_timer/application/recording_upload_controller.dart';
import 'package:orion/features/lap_timer/presentation/session_saved_screen.dart';
import 'package:orion/features/lap_timer/presentation/stopwatch_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/ready_tile.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/summary/driver_score_card.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/spring/spring_bluetooth_service.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_flow_test.dart' as auth_flow;
import 'support/cuttable_link.dart';
import 'support/live_server.dart';
import 'support/perseus.dart';
import 'support/replayed_gps.dart';
import 'support/replayed_radio.dart';
import 'support/sharing_flow.dart';
import 'support/test_circuit.dart';

/// The whole app against a real Perseus: accounts, a drive from the start line
/// to its scores, an upload that loses its connection, a drive on a RaceBox and
/// an OBD-II adapter, and two drivers sharing with each other.
/// `.github/workflows/nightly-e2e.yml` runs it, and `docs/end-to-end-tests.md`
/// says how to run it by hand.
///
/// Every flow makes its own account and its own track, so nothing here depends
/// on what is in the database.
///
/// Drives run in real time, because the recorder, the server and Android's
/// location service all go by the clock.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  if (!useLiveServer) {
    throw StateError(
      'These tests need a real server. See docs/end-to-end-tests.md.',
    );
  }

  setUpAll(ensureLiveTestUser);
  setUp(_forgetEverything);

  // --- helpers -------------------------------------------------------------

  /// `pumpAndSettle` never returns while a lap clock is running.
  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitUntil(
    WidgetTester tester,
    String what,
    FutureOr<bool> Function() test, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final Stopwatch clock = Stopwatch()..start();
    while (clock.elapsed < timeout) {
      if (await test()) return;
      await tester.pump(const Duration(milliseconds: 200));
    }
    fail('Waited ${timeout.inSeconds} s for $what');
  }

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    await waitUntil(
      tester,
      '$finder',
      () => finder.evaluate().isNotEmpty,
      timeout: timeout,
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await binding.takeScreenshot('nightly_$name');
  }

  Finder button(String label) => find.widgetWithText(RlButton, label);

  /// Opens the app as [driver] and waits for [trackName] on the timer: the
  /// catalogue has synced and the phone knows where it is.
  Future<void> openTimer(
    WidgetTester tester,
    PerseusDriver driver,
    String trackName,
    List<Override> overrides,
  ) async {
    await pumpOrionApp(
      tester,
      account: (email: driver.email, password: PerseusDriver.password),
      always: overrides,
    );
    await binding.convertFlutterSurfaceToImage();
    await waitFor(tester, find.byType(HomeShell));
    await waitFor(
      tester,
      find.textContaining(trackName),
      timeout: const Duration(minutes: 1),
    );
  }

  Future<void> startSession(WidgetTester tester) async {
    await tap(tester, button('Start session'));
    await waitFor(tester, find.byType(StopwatchScreen));
  }

  Future<void> endSession(WidgetTester tester) async {
    await tap(tester, find.text('End session').last);
    await waitFor(tester, find.text('End this session?'));
    await tap(tester, button('End session').last);
    await waitFor(tester, find.byType(SessionSavedScreen));
  }

  /// The one session Perseus has for [driver].
  Future<String> onlySession(PerseusDriver driver) async {
    final List<Map<String, Object?>> sessions = await driver.sessions();
    expect(sessions, hasLength(1), reason: 'one drive makes one session');
    return sessions.single['id']! as String;
  }

  /// Timed laps that were finished, in milliseconds, as Perseus stored them.
  Future<List<int>> finishedLaps(PerseusDriver driver, String sessionId) async {
    return <int>[
      for (final Map<String, Object?> lap in await driver.laps(sessionId))
        if (lap['lap_number'] case final int number when number > 0)
          if (lap['duration_ms'] case final int duration) duration,
    ];
  }

  void expectLaps(
    List<int> measured,
    TestDrive drive, {
    required int withinMs,
  }) {
    debugPrint('Laps: $measured ms, truly ${drive.lapSeconds} s');
    expect(measured, hasLength(drive.paces.length));
    for (int i = 0; i < measured.length; i++) {
      expect(
        measured[i],
        closeTo(drive.lapSeconds[i] * 1000, withinMs),
        reason: 'lap ${i + 1}',
      );
    }
  }

  /// Waits for Perseus to analyse the session, then checks that the app shows
  /// the same best lap.
  ///
  /// [scored] is for a drive good enough to get an overall score. Perseus
  /// withholds it from one recorded once a second, which is all most phones do.
  Future<void> checkSummary(
    WidgetTester tester,
    PerseusDriver driver,
    String sessionId, {
    required bool scored,
  }) async {
    Map<String, Object?>? summary;
    await waitUntil(tester, 'Perseus to analyse the session', () async {
      summary = await driver.summary(sessionId);
      return summary != null;
    }, timeout: const Duration(minutes: 2));
    debugPrint('Summary: $summary');
    for (final Map<String, Object?> lap in await driver.laps(sessionId)) {
      debugPrint(
        'Lap ${lap['lap_number']}: ${lap['duration_ms']} ms, '
        '${lap['quality']} ${lap['quality_reason'] ?? ''}',
      );
    }
    if (scored) {
      expect(summary!['score_overall'], isA<num>(), reason: '$summary');
    }

    await tap(tester, button('View summary'));
    await waitFor(tester, find.byType(SessionSummaryScreen));
    // Perseus can turn down every lap of a drive recorded once a second, which
    // leaves it without a best one.
    final int? best = summary!['best_lap_ms'] as int?;
    if (scored) expect(best, isNotNull, reason: '$summary');
    if (best != null) {
      await waitFor(
        tester,
        find.text(LapTime.fromMilliseconds(best).shortLabel),
        timeout: const Duration(minutes: 1),
      );
    }
    await waitFor(
      tester,
      find.byType(DriverScoreCard),
      timeout: const Duration(minutes: 1),
    );
  }

  // --- the flows -----------------------------------------------------------

  group('accounts', auth_flow.main);

  testWidgets('a drive on phone GPS becomes lap times and a summary', (
    WidgetTester tester,
  ) async {
    final TestCircuit circuit = TestCircuit(
      centre: const GeoPoint(latitude: 39.50, longitude: -116.50),
    );
    final TestDrive drive = TestDrive(
      circuit,
      paces: const <double>[0.94, 0.97, 1, 0.98],
    );
    final DriveClock clock = DriveClock(drive);
    final PerseusDriver driver = await PerseusDriver.create('phone');
    await driver.addTrack('Phone GPS Raceway', circuit);

    // On Android the emulator itself moves, so this goes through Android's
    // location service. Nothing in here can move an iOS simulator.
    final EmulatorGps? emulator = Platform.isAndroid
        ? await EmulatorGps.start(clock)
        : null;
    addTearDown(() => emulator?.stop());

    await openTimer(tester, driver, 'Phone GPS Raceway', <Override>[
      if (emulator == null)
        locationServiceProvider.overrideWithValue(replayedPhone(clock, hz: 1)),
    ]);
    await shot(tester, '20_timer');
    // The app restarts its receiver as a session starts, and stops it at the
    // end.
    await emulator?.pause();
    await startSession(tester);
    emulator?.drive();
    clock.go();
    await waitUntil(
      tester,
      'the drive to end',
      () => clock.isOver,
      timeout: drive.duration * 2,
    );
    await shot(tester, '21_stopwatch');
    await emulator?.pause();
    await endSession(tester);
    await waitFor(
      tester,
      find.text('Uploaded'),
      timeout: const Duration(minutes: 1),
    );
    await shot(tester, '22_uploaded');

    final String sessionId = await onlySession(driver);
    // Phone GPS says where the car is about once a second.
    expectLaps(await finishedLaps(driver, sessionId), drive, withinMs: 1500);
    await checkSummary(tester, driver, sessionId, scored: false);
    await shot(tester, '23_summary');
  });

  testWidgets('an upload that loses its connection loses nothing', (
    WidgetTester tester,
  ) async {
    final TestCircuit circuit = TestCircuit(
      centre: const GeoPoint(latitude: 39.50, longitude: -116.00),
    );
    final TestDrive drive = TestDrive(circuit, paces: const <double>[0.97, 1]);
    final DriveClock clock = DriveClock(drive);
    final PerseusDriver driver = await PerseusDriver.create('offline');
    await driver.addTrack('Lost Signal Raceway', circuit);
    final CuttableLink link = await CuttableLink.to(liveApiBaseUrl);
    addTearDown(link.close);

    final AppConfig config = AppConfig.fromEnvironment();
    await openTimer(tester, driver, 'Lost Signal Raceway', <Override>[
      locationServiceProvider.overrideWithValue(replayedPhone(clock, hz: 10)),
      appConfigProvider.overrideWithValue(
        AppConfig(
          environment: config.environment,
          apiBaseUrl: link.url,
          connectTimeout: config.connectTimeout,
          receiveTimeout: config.receiveTimeout,
          firebaseAuthEmulatorHost: config.firebaseAuthEmulatorHost,
          mapboxToken: config.mapboxToken,
        ),
      ),
    ]);
    await startSession(tester);
    clock.go();
    await waitUntil(
      tester,
      'the drive to end',
      () => clock.isOver,
      timeout: drive.duration * 2,
    );

    // 1. The connection goes while the recording is being sent.
    link.state = LinkState.dropsMidUpload;
    await endSession(tester);
    await waitFor(tester, button('Try again'));
    expect(find.text('Not uploaded yet'), findsOneWidget);
    expect(link.cutUploads, 1);
    expect(await driver.sessions(), isEmpty);
    await shot(tester, '30_not_uploaded');

    // What the phone is holding, before any of it can be sent again.
    final ProviderContainer app = ProviderScope.containerOf(
      tester.element(find.byType(OrionApp)),
    );
    final RecordedSession recording = (await app.read(
      recordingsProvider.future,
    )).single;
    final List<RecordedSample> kept = await app
        .read(recordingStoreProvider)
        .samplesFor(recording.id);
    final List<RecordedLap> keptLaps = await app
        .read(recordingStoreProvider)
        .lapsFor(recording.id);
    expect(kept.length, greaterThan(drive.duration.inSeconds * 5));

    // 2. Trying again with no connection keeps it.
    await tap(tester, button('Try again'));
    await waitFor(tester, button('Try again'));
    expect(find.text('Not uploaded yet'), findsOneWidget);

    // 3. Perseus stores it, but the phone never hears.
    link.state = LinkState.losesTheReply;
    await tap(tester, button('Try again'));
    await waitUntil(
      tester,
      'the reply to be lost',
      () => link.cutUploads == 2,
      timeout: const Duration(minutes: 1),
    );
    await waitFor(tester, button('Try again'));
    final String stored = await onlySession(driver);

    // 4. Back online, the same drive must not become a second session.
    link.state = LinkState.up;
    await tap(tester, button('Try again'));
    await waitFor(
      tester,
      find.text('Uploaded'),
      timeout: const Duration(minutes: 1),
    );
    await shot(tester, '31_uploaded');
    expect(await onlySession(driver), stored);
    expect(await driver.samples(stored), hasLength(kept.length));
    final List<int> laps = await finishedLaps(driver, stored);
    expect(laps, <int>[
      for (final RecordedLap lap in keptLaps)
        if (lap.lapNumber > 0 && lap.durationMs != null) lap.durationMs!,
    ]);
    expectLaps(laps, drive, withinMs: 250);
  });

  testWidgets('a RaceBox and an adapter record through a dropout', (
    WidgetTester tester,
  ) async {
    final TestCircuit circuit = TestCircuit(
      centre: const GeoPoint(latitude: 39.50, longitude: -115.50),
    );
    final TestDrive drive = TestDrive(
      circuit,
      paces: const <double>[0.95, 0.97, 1, 0.98, 0.99],
    );
    final DriveClock clock = DriveClock(drive);
    final PerseusDriver driver = await PerseusDriver.create('racebox');
    await driver.addTrack('RaceBox Raceway', circuit);
    final ReplayedRadio radio = ReplayedRadio(clock);

    await openTimer(tester, driver, 'RaceBox Raceway', <Override>[
      locationServiceProvider.overrideWithValue(replayedPhone(clock, hz: 1)),
      bluetoothServiceProvider.overrideWith((Ref ref) {
        final SpringBluetoothService service = SpringBluetoothService(radio);
        ref.onDispose(service.dispose);
        return service;
      }),
    ]);

    await tap(tester, find.byType(ReadyTile).first);
    await tap(tester, find.text('GPS device'));
    await tap(tester, find.text('Pair a GPS device'));
    await tap(tester, find.text('RaceBox'));
    await tap(tester, find.text(ReplayedRadio.raceBoxName));
    await waitFor(tester, find.text('25 Hz · In use'));
    await shot(tester, '40_racebox_paired');
    await tap(tester, find.byType(RlIconButton).first);

    await tap(tester, find.byType(ReadyTile).last);
    await tap(tester, find.text('Pair OBD-II adapter'));
    await tap(tester, find.text(ReplayedRadio.adapterName));
    await waitFor(tester, find.text('Engine channels'));
    await tap(tester, find.byType(RlIconButton).first);
    expect(await driver.devices(), hasLength(2));

    await startSession(tester);
    clock.go();

    // The RaceBox goes quiet for six seconds in the middle of lap 2.
    final Duration off = drive.startOfLap(2) + const Duration(seconds: 12);
    await waitUntil(
      tester,
      'lap 2',
      () => clock.elapsed >= off,
      timeout: drive.duration,
    );
    radio.raceBoxOff();
    await waitFor(tester, find.text('GPS signal lost'));
    await shot(tester, '41_signal_lost');
    await waitUntil(
      tester,
      'the RaceBox to come back',
      () => clock.elapsed >= off + const Duration(seconds: 6),
    );
    radio.raceBoxOn();
    await waitUntil(
      tester,
      'GPS to reconnect',
      () => find.text('GPS signal lost').evaluate().isEmpty,
      timeout: const Duration(seconds: 12),
    );

    await waitUntil(
      tester,
      'the drive to end',
      () => clock.isOver,
      timeout: drive.duration * 2,
    );
    await shot(tester, '42_stopwatch');
    await endSession(tester);
    await waitFor(
      tester,
      find.text('Uploaded'),
      timeout: const Duration(minutes: 1),
    );

    final String sessionId = await onlySession(driver);
    // The dropout is nowhere near the line, so it costs no lap.
    expectLaps(await finishedLaps(driver, sessionId), drive, withinMs: 100);

    final List<Map<String, Object?>> samples = await driver.samples(sessionId);
    final List<double> at = <double>[
      for (final Map<String, Object?> sample in samples)
        (sample['elapsed_s']! as num).toDouble(),
    ];
    final List<double> gaps = <double>[
      for (int i = 1; i < at.length; i++)
        if (at[i] - at[i - 1] > 2) at[i] - at[i - 1],
    ];
    expect(gaps, hasLength(1), reason: 'one dropout leaves one gap');
    expect(gaps.single, inInclusiveRange(5, 20));
    expect(
      samples.length / (drive.duration.inSeconds - gaps.single),
      greaterThan(15),
      reason: 'samples a second while the RaceBox was on',
    );

    final Set<String> channels = <String>{
      for (final Map<String, Object?> sample in samples)
        if (sample['obd'] case final Map<String, Object?> obd) ...obd.keys,
    };
    expect(channels, containsAll(<String>['Engine RPM', 'Throttle (%)']));

    await checkSummary(tester, driver, sessionId, scored: true);
    await shot(tester, '43_summary');
  });

  testWidgets(
    'two drivers follow each other, share, and take it back',
    (WidgetTester tester) => runSharingFlow(
      tester,
      openApp: (PerseusDriver me) async {
        await pumpOrionApp(
          tester,
          account: (email: me.email, password: PerseusDriver.password),
        );
        await binding.convertFlutterSurfaceToImage();
      },
      shot: (String name) => shot(tester, name),
    ),
  );
}

/// Clears what an earlier flow left on the phone, so one that failed half way
/// can't fail the next.
Future<void> _forgetEverything() async {
  await (await SharedPreferences.getInstance()).clear();
  final Directory documents = await getApplicationDocumentsDirectory();
  await for (final FileSystemEntity file in documents.list()) {
    final String name = file.uri.pathSegments.lastWhere(
      (String part) => part.isNotEmpty,
    );
    if (file is File && name.startsWith('orion.sqlite')) await file.delete();
  }
}
