import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/lap_timer/presentation/lap_timer_screen.dart';
import 'package:orion/features/lap_timer/presentation/stopwatch_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/ready_tile.dart';
import 'package:orion/features/shell/shell_tab.dart';
import 'package:orion/features/tracks/application/track_wizard_controller.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/features/tracks/presentation/track_wizard_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/screen/screen_providers.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_sheet.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_screen_wake_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

StoredTrackConfig _config({
  String trackId = 'summit',
  bool withStartLine = true,
}) {
  return StoredTrackConfig(
    id: '$trackId-club',
    trackId: trackId,
    name: 'Club',
    isDefault: true,
    official: true,
    length: const Distance.fromMetres(3219),
    corners: '[[39.1,-77.9],[39.2,-77.95],[39.15,-77.8]]',
    startLine: withStartLine ? '[39.1,-77.9,39.11,-77.91]' : null,
  );
}

final StoredTrack _summit = storedTrack(
  id: 'summit',
  name: 'Summit Point',
  configs: <StoredTrackConfig>[_config()],
);

/// A fix the phone has already produced.
///
/// The pre-flight gate refuses to release Start until one has arrived, so
/// nearly every test here needs the GPS preview to be live — the same thing a
/// driver standing in the assembly area with a lock has.
final PositionFix _fix = PositionFix(
  position: const GeoPoint(latitude: 39.1, longitude: -77.9),
  timestamp: DateTime.utc(2026, 7, 20, 10),
  accuracyM: 4,
);

Widget _host({
  bool withTrack = true,
  StoredTrack? overrideTrack,
  RecordingStore? recordingStore,
  LocationAvailability availability = LocationAvailability.grantedAlways,
  ScriptedHttpService? http,
  bool hasFix = true,
  Stream<PositionFix>? fixes,
  String? pairedObdAdapter,
  String? pairedRaceBox,
  GpsSourcePreference? gpsSourcePreference,
  bool dark = false,
  List<StoredTrack> catalogue = const <StoredTrack>[],
  GeoPoint? here,
  List<StoredSession> history = const <StoredSession>[],
}) {
  final StoredTrack? track = withTrack ? (overrideTrack ?? _summit) : null;
  final InMemoryKeyValueStore keyValueStore = InMemoryKeyValueStore();
  if (track != null) {
    keyValueStore.setString('lapTimer.trackConfigId', track.configs.first.id);
  }
  if (pairedObdAdapter != null) {
    keyValueStore.setString(pairedObdAdapterKey, pairedObdAdapter);
  }
  if (pairedRaceBox != null) {
    keyValueStore.setString(pairedRaceBoxKey, pairedRaceBox);
  }
  if (gpsSourcePreference != null) {
    keyValueStore.setString(gpsSourcePreferenceKey, gpsSourcePreference.name);
  }

  final FakeBluetoothService bluetooth = FakeBluetoothService();
  if (pairedObdAdapter != null) {
    // Paired, and not answering — the only shape that reaches the pre-start
    // warning at all.
    bluetooth.connectFailures[pairedObdAdapter] = const BluetoothFailure(
      BluetoothFailureReason.deviceNotFound,
    );
  }
  if (pairedRaceBox != null) {
    // Same shape, and the only one worth setting up: a logger that answers
    // needs no fallback, and the fallback is the whole reason a test pairs one
    // here.
    bluetooth.connectFailures[pairedRaceBox] = const BluetoothFailure(
      BluetoothFailureReason.deviceNotFound,
    );
  }

  return ProviderScope(
    overrides: <Override>[
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[?track, ...catalogue]),
      ),
      mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
      linkServiceProvider.overrideWithValue(FakeLinkService()),
      recordingStoreProvider.overrideWithValue(
        recordingStore ?? FakeRecordingStore(),
      ),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(history)),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(state: availability, position: here),
      ),
      httpServiceProvider.overrideWithValue(
        http ?? ScriptedHttpService(<Object?>[]),
      ),
      screenWakeServiceProvider.overrideWithValue(FakeScreenWakeService()),
      // Without this the link-state stream reaches a platform channel and
      // the readiness tiles never resolve.
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      gpsPreviewProvider.overrideWith(
        (Ref ref) =>
            fixes ??
            (hasFix
                ? Stream<PositionFix>.value(_fix)
                : const Stream<PositionFix>.empty()),
      ),
      keyValueStoreProvider.overrideWithValue(keyValueStore),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const LapTimerScreen(),
    ),
  );
}

/// Walks from the pre-flight GPS tile to the notice that can actually clear a
/// location blocker.
///
/// The tile no longer raises the prompt where it stands: it opens Recording
/// settings, and the GPS page under that is where the source, its accuracy and
/// its permissions all live. The escalation being tested is the same one — it
/// is just two taps further in, and the walk is written down once here so the
/// tests below stay about the permission rather than about the route.
Future<void> _tapGpsPermissionAction(
  WidgetTester tester,
  String actionLabel,
) async {
  // One hop now, not two: the GPS tile opens the GPS screen itself rather
  // than an index that leads to it.
  await tester.tap(find.byType(ReadyTile).first);
  await tester.pumpAndSettle();

  await tester.tap(find.text(actionLabel));
  await tester.pumpAndSettle();
}

/// Back out to the timer, so an assertion about the Start button is made
/// against the Start button rather than whatever the top route happens to
/// have.
Future<void> _popToTimer(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows an empty state and points at the Tracks tab', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(withTrack: false));
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    // The app opens here, so the move to the catalogue is a real one rather
    // than a no-op against the default.
    expect(container.read(shellTabProvider), ShellTab.lapTimer);

    await tester.tap(find.text('Tracks'));
    await tester.pumpAndSettle();

    expect(container.read(shellTabProvider), ShellTab.tracks);
  });

  testWidgets('carries the best session driven on this layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        history: <StoredSession>[
          StoredSession(
            id: 'slower',
            userId: 'user-1',
            trackConfigId: 'summit-club',
            summary: const StoredSessionSummary(
              bestLapMs: 92410,
              scoreOverall: 9.1,
            ),
          ),
          StoredSession(
            id: 'quicker',
            userId: 'user-1',
            trackConfigId: 'summit-club',
            summary: const StoredSessionSummary(
              bestLapMs: 88412,
              scoreOverall: 7.6,
            ),
          ),
          // Another layout's afternoon, quicker than either: a club lap and a
          // full-course lap are not the same record.
          StoredSession(
            id: 'other-layout',
            userId: 'user-1',
            trackConfigId: 'summit-full',
            summary: const StoredSessionSummary(
              bestLapMs: 61000,
              scoreOverall: 9.9,
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1:28.412'), findsOneWidget);
    // The quicker session's score, not the higher one — both numbers describe
    // the same drive.
    expect(find.text('7.6'), findsOneWidget);
    expect(find.text('9.1'), findsNothing);
    expect(find.text('1:01.000'), findsNothing);
  });

  testWidgets('says nothing about history on a layout with none', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Summit Point'), findsOneWidget);
    expect(find.text('Best lap'), findsNothing);
  });

  testWidgets('shows the selected track and a working Start button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Summit Point'), findsOneWidget);
    expect(find.text('Start session'), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );

    await tester.tap(find.text('Start session'));
    // A fullscreen route's content starts out offstage while the platform
    // transition measures it, so the default `find.byType` — which skips
    // offstage widgets — misses it on the very first pump.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

    // The recorder is headless and outlives the screen by design — leaving
    // it running would leak into the next test, so stop it explicitly
    // before the widget tree is torn down.
    //
    // `runAsync` matters here even with a pure in-memory store: `stop()`
    // cancels the location subscription and awaits a chain of Futures that,
    // under `testWidgets`, only resolves while a pump is actively running —
    // a bare `await` outside one never completes.
    await tester.runAsync(
      () => container.read(sessionRecorderProvider.notifier).stop(),
    );
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('a layout with no start line explains why it cannot be timed', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        overrideTrack: storedTrack(
          id: 'kart',
          name: 'Allsports Grand Prix',
          configs: <StoredTrackConfig>[
            _config(trackId: 'kart', withStartLine: false),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("This layout can't be timed"), findsOneWidget);
    // The call to action stays put and goes grey. A screen with no visible
    // action reads as broken, not as blocked.
    expect(find.text('Start session'), findsOneWidget);
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNull,
    );
  });

  testWidgets('a denied permission blocks start, and the GPS tile asks again '
      'on tap', (WidgetTester tester) async {
    await tester.pumpWidget(_host(availability: LocationAvailability.denied));
    await tester.pumpAndSettle();

    // The call to action stays put and goes grey. A screen with no visible
    // action reads as broken, not as blocked. No card explains why — the
    // tile's colour does, and tapping it acts.
    expect(find.text('Start session'), findsOneWidget);
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNull,
    );

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService;

    await _tapGpsPermissionAction(tester, 'Allow location');

    expect(service.didRequestAlways, isTrue);
  });

  testWidgets('foreground-only access still asks for the background tier', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(availability: LocationAvailability.grantedWhileInUse),
    );
    await tester.pumpAndSettle();

    // The call to action stays put and goes grey. A screen with no visible
    // action reads as broken, not as blocked.
    expect(find.text('Start session'), findsOneWidget);
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNull,
    );

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService
          ..grantOnRequestAlways = LocationAvailability.grantedAlways;

    await _tapGpsPermissionAction(tester, 'Allow location');

    expect(service.didRequestAlways, isTrue);
    expect(service.didOpenAppSettings, isFalse);

    await _popToTimer(tester);

    // The invalidate has to land too, or the button stays grey after the
    // grant that should have freed it.
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNotNull,
    );
  });

  testWidgets('a background escalation the OS refuses to prompt for falls back '
      'to settings', (WidgetTester tester) async {
    // The reported bug: on Android 11+ the background tier is only grantable
    // from the settings page and no dialog is ever shown, so an escalation
    // that leaves the answer exactly where it was is not a refusal — it is a
    // prompt that never happened, and the tap must go somewhere.
    await tester.pumpWidget(
      _host(availability: LocationAvailability.grantedWhileInUse),
    );
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService;

    await _tapGpsPermissionAction(tester, 'Allow location');

    expect(service.didRequestAlways, isTrue);
    expect(service.didOpenAppSettings, isTrue);
  });

  testWidgets('a fresh denial is not bounced straight into settings', (
    WidgetTester tester,
  ) async {
    // Same fallback, and the case it must not fire on: someone who has just
    // been shown a prompt and tapped Deny gets left alone.
    await tester.pumpWidget(_host(availability: LocationAvailability.denied));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService;

    await _tapGpsPermissionAction(tester, 'Allow location');

    expect(service.didOpenAppSettings, isFalse);
  });

  testWidgets('a permanent denial routes to system settings instead', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(availability: LocationAvailability.deniedForever),
    );
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService;

    await _tapGpsPermissionAction(tester, 'Open settings');

    expect(service.didOpenAppSettings, isTrue);
  });

  testWidgets('lists a recording waiting to upload', (
    WidgetTester tester,
  ) async {
    final RecordingStore store = FakeRecordingStore();
    await store.startRecording(
      id: 'rec-1',
      trackConfigId: 'summit-club',
      sessionType: SessionType.circuit,
      startedAt: DateTime.utc(2026, 7, 20, 10),
    );
    await store.appendSamples('rec-1', <RecordedSample>[
      RecordedSample(
        lapNumber: 1,
        elapsedS: 60,
        lat: 39.1,
        lng: -77.9,
        recordedAt: DateTime.utc(2026, 7, 20, 10, 1),
      ),
    ]);
    await store.finishRecording('rec-1', DateTime.utc(2026, 7, 20, 10, 20));

    // A `pending` recording gets swept up by the upload the screen kicks
    // off on open — offline is the ordinary case at a track, so it needs a
    // scripted network failure rather than an empty script, which throws
    // instead of failing the request cleanly.
    await tester.pumpWidget(
      _host(
        recordingStore: store,
        http: ScriptedHttpService(<Object?>[const NetworkFailure()]),
      ),
    );
    await tester.pumpAndSettle();

    // The section header is rendered upper-cased by RlSectionHeader.
    expect(find.text('Not yet uploaded'), findsOneWidget);
  });

  testWidgets('a failed upload offers retry and discard', (
    WidgetTester tester,
  ) async {
    final RecordingStore store = FakeRecordingStore();
    await store.startRecording(
      id: 'rec-1',
      trackConfigId: 'summit-club',
      sessionType: SessionType.circuit,
      startedAt: DateTime.utc(2026, 7, 20, 10),
    );
    await store.finishRecording('rec-1', DateTime.utc(2026, 7, 20, 10, 20));
    await store.setUploadState(
      'rec-1',
      RecordingUploadState.failed,
      failureMessage: 'a duplicate session already exists',
    );

    await tester.pumpWidget(_host(recordingStore: store));
    await tester.pumpAndSettle();

    expect(find.textContaining('Upload failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Discard'), findsOneWidget);

    // The row's own button opens a confirm sheet, which repeats the same
    // "Discard" label on its confirm action — so the second tap has to be
    // scoped to the sheet to avoid hitting the (still-present) row button.
    await tester.ensureVisible(find.text('Discard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(RlSheet), matching: find.text('Discard')),
    );
    await tester.pumpAndSettle();

    expect(await store.recordingById('rec-1'), isNull);
  });

  testWidgets('a bare phone reads as ready, not as a fault', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Phone GPS'), findsOneWidget);
    expect(find.text('Not paired'), findsOneWidget);
    // A driver with no hardware at all can drive. Nothing here is a problem.
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNotNull,
    );
  });

  testWidgets('no fix yet holds the start button and says why', (
    WidgetTester tester,
  ) async {
    // The complaint this whole gate exists for: the stopwatch used to open on
    // "Waiting for GPS…", where the driver could do nothing about it.
    await tester.pumpWidget(_host(hasFix: false));
    // Not pumpAndSettle: a slot that is still working pulses, and a repeating
    // pulse never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Waiting for a GPS fix…'), findsOneWidget);
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNull,
    );
  });

  testWidgets(
    'drawing a track points the timer at it and comes straight back',
    (WidgetTester tester) async {
      // A driver at a venue Orion has never heard of draws it and starts a
      // session. Nothing in between: no layout list to pick the one layout they
      // just drew out of, and no route left standing over the timer.
      //
      // The catalogue holds what the save's sync would have written, which is
      // where the timer reads the new track's layout from.
      await tester.pumpWidget(
        _host(
          withTrack: false,
          // The editor frames the map on where the phone is, and draws nothing
          // without a position.
          here: _fix.position,
          catalogue: <StoredTrack>[
            storedTrack(
              id: 'track-new',
              name: 'Airfield Sprint',
              userId: 'me',
              configs: <StoredTrackConfig>[_config(trackId: 'track-new')],
            ),
          ],
          http: ScriptedHttpService(<Object?>[
            <String, Object?>{'id': 'track-new', 'name': 'Airfield Sprint'},
            <String, Object?>{
              'id': 'track-new-club',
              'track_id': 'track-new',
              'name': 'Club',
            },
            <String, Object?>{'tracks': <Object?>[]},
          ]),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Draw a track'));
      await tester.pumpAndSettle();

      // 1 · Basics.
      await tester.enterText(find.byType(RlTextField).first, 'Airfield Sprint');
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // 2 · Outline, drawn rather than driven.
      await tester.tap(find.text('Draw on the map'));
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      final Offset centre = tester.getCenter(find.byType(RlMap));
      for (final Offset at in <Offset>[
        centre + const Offset(-60, -40),
        centre + const Offset(60, -40),
        centre + const Offset(60, 40),
        centre + const Offset(-60, 40),
      ]) {
        await tester.tapAt(at);
        await tester.pump();
      }
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // 3 · Start line, tapped onto the outline; then 4 and 5.
      // Where on screen the outline lands depends on the map's framing, so
      // the tap is made on the outline itself.
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(TrackWizardScreen)),
      );
      final GeoPoint onOutline = container
          .read(trackWizardProvider(const NewTrackWizard()))
          .outline!
          .points
          .first;
      container
          .read(trackWizardProvider(const NewTrackWizard()).notifier)
          .tapOutline(onOutline, toleranceMetres: 10);
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save track'));
      await tester.pumpAndSettle();

      expect(find.byType(TrackDetailScreen), findsNothing);
      expect(find.byType(TrackWizardScreen), findsNothing);
      expect(find.text('Airfield Sprint'), findsOneWidget);
      expect(find.text('Start session'), findsOneWidget);
    },
  );

  testWidgets('tapping the track card opens the layout screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Summit Point'));
    await tester.pumpAndSettle();

    expect(find.byType(TrackDetailScreen), findsOneWidget);
    expect(find.text('Club'), findsWidgets);
  });

  testWidgets('an adapter that will not answer warns first, and can be waved '
      'off', (WidgetTester tester) async {
    await tester.pumpWidget(_host(pairedObdAdapter: 'obd-1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start session'));
    await tester.pumpAndSettle();

    expect(find.text('Start without your adapter?'), findsOneWidget);

    await tester.tap(find.text('Start anyway'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    await tester.runAsync(
      () => container.read(sessionRecorderProvider.notifier).stop(),
    );
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('hardware nobody owns is never warned about', (
    WidgetTester tester,
  ) async {
    // Asking a driver with no OBD adapter about their OBD adapter before every
    // single session is how a warning stops being read.
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    await tester.runAsync(
      () => container.read(sessionRecorderProvider.notifier).stop(),
    );
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('dismissing the warning does not start anything', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedObdAdapter: 'obd-1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start session'));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('a logger that will not answer offers the phone instead', (
    WidgetTester tester,
  ) async {
    // The complaint: a RaceBox that died left Start greyed out and the driver
    // with no way to time the session on the phone in their hand.
    await tester.pumpWidget(_host(pairedRaceBox: 'RACEBOX-123'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    expect(container.read(sessionReadinessProvider).canStart, isFalse);

    await tester.tap(find.text('Start session'));
    await tester.pumpAndSettle();

    // Asked, not assumed. Switching receivers behind a driver's back would
    // record a session at 1 Hz without ever saying so.
    expect(find.text("Use your phone's GPS?"), findsOneWidget);
    expect(container.read(phoneGpsOverrideProvider), isFalse);

    await tester.tap(find.text('Use phone GPS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(container.read(phoneGpsOverrideProvider), isTrue);
    expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

    await tester.runAsync(
      () => container.read(sessionRecorderProvider.notifier).stop(),
    );
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('the fallback waits for a fix rather than opening a stopwatch '
      'with nothing to show', (WidgetTester tester) async {
    // The gate does not move just because the source did: a driver who has
    // committed to a session can do nothing about a receiver still searching,
    // and one still on this screen can put the phone on the dash.
    final StreamController<PositionFix> fixes =
        StreamController<PositionFix>.broadcast();
    addTearDown(fixes.close);

    await tester.pumpWidget(
      _host(pairedRaceBox: 'RACEBOX-123', fixes: fixes.stream),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use phone GPS'));
    // Not `pumpAndSettle`: the waiting state animates for as long as it is up,
    // which is the point of it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Finding you'), findsOneWidget);
    expect(find.byType(StopwatchScreen, skipOffstage: false), findsNothing);

    fixes.add(_fix);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    await tester.runAsync(
      () => container.read(sessionRecorderProvider.notifier).stop(),
    );
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('backing out of the fallback starts nothing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RACEBOX-123'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(StopwatchScreen, skipOffstage: false), findsNothing);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    expect(container.read(phoneGpsOverrideProvider), isFalse);
  });

  testWidgets(
    'a standing preference for the phone wins even with a connected RaceBox',
    (WidgetTester tester) async {
      // The RaceBox answers fine here — no `connectFailures` entry — so the
      // only reason the phone should be covering GPS is the persisted
      // preference, not a fallback.
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RACEBOX-123',
          gpsSourcePreference: GpsSourcePreference.phone,
        ),
      );
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(LapTimerScreen)),
      );
      expect(container.read(sessionReadinessProvider).gps.usesPhone, isTrue);
      expect(find.text('Phone GPS'), findsOneWidget);
    },
  );

  testWidgets('the whole screen renders in the dark theme too', (
    WidgetTester tester,
  ) async {
    // Every colour on this screen resolves through `context.palette`, so the
    // dark theme is not a variation to check by eye once — it is a second set
    // of lookups that must all exist. A missing slot throws here rather than
    // shipping as an invisible tile.
    await tester.pumpWidget(_host(dark: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Summit Point'), findsOneWidget);
    expect(find.text('Phone GPS'), findsOneWidget);
    expect(find.text('Start session'), findsOneWidget);
  });

  group('the discipline chooser', () {
    testWidgets('switching to a free drive drops the track requirement', (
      WidgetTester tester,
    ) async {
      // No track anywhere, which is the state that dead-ends the circuit
      // timer entirely.
      await tester.pumpWidget(_host(withTrack: false));
      await tester.pumpAndSettle();
      expect(find.byType(RlEmptyState), findsOneWidget);

      await tester.tap(find.text('Free drive'));
      await tester.pumpAndSettle();

      // The empty state is gone: a free drive needs nowhere in particular.
      expect(find.byType(RlEmptyState), findsNothing);
      expect(
        find.text('No lap timing, basic data logging only.'),
        findsOneWidget,
      );
      expect(find.text('Start session'), findsOneWidget);
    });

    testWidgets('a free drive opens the stopwatch and records its type', (
      WidgetTester tester,
    ) async {
      final FakeRecordingStore store = FakeRecordingStore();
      await tester.pumpWidget(_host(withTrack: false, recordingStore: store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Free drive'));
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(LapTimerScreen)),
      );

      await tester.tap(find.text('Start session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(StopwatchScreen, skipOffstage: false), findsOneWidget);

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final RecordedSession recording = (await store.recordingById(id))!;
      expect(recording.sessionType, SessionType.freeDrive);
      // Nothing was selected, so nothing is attached — and the server takes
      // the two independently.
      expect(recording.trackConfigId, isNull);

      await tester.runAsync(
        () => container.read(sessionRecorderProvider.notifier).stop(),
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('a free drive attaches no track, even with one selected', (
      WidgetTester tester,
    ) async {
      final FakeRecordingStore store = FakeRecordingStore();
      // Summit Point is selected, and the circuit timer is pointed at it.
      await tester.pumpWidget(_host(recordingStore: store));
      await tester.pumpAndSettle();
      expect(find.text('Summit Point'), findsOneWidget);

      await tester.tap(find.text('Free drive'));
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(LapTimerScreen)),
      );

      await tester.tap(find.text('Start session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final RecordedSession recording = (await store.recordingById(id))!;
      expect(recording.sessionType, SessionType.freeDrive);
      // The selected layout is the *lap timer's*, and a free drive is by
      // definition not being driven at it. Filing the drive under Summit
      // Point because the timer happened to be pointed there would put a
      // trip to the shops in the circuit's session list.
      expect(recording.trackConfigId, isNull);

      await tester.runAsync(
        () => container.read(sessionRecorderProvider.notifier).stop(),
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('only circuit and free drive are offered', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pumpAndSettle();

      expect(find.text('Circuit'), findsOneWidget);
      expect(find.text('Free drive'), findsOneWidget);
      // Perseus defines them and this app can read them back, but neither is
      // something Orion can honestly run yet.
      expect(find.text('Hill climb'), findsNothing);
      expect(find.text('Drag'), findsNothing);
    });
  });
}
