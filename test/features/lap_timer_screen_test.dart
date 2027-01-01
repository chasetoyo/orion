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
import 'package:orion/features/devices/presentation/pairing_screen.dart';
import 'package:orion/features/lap_timer/application/gps_preview.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/lap_timer/application/session_type_controller.dart';
import 'package:orion/features/lap_timer/presentation/lap_timer_screen.dart';
import 'package:orion/features/lap_timer/presentation/preflight_screen.dart';
import 'package:orion/features/lap_timer/presentation/stopwatch_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/ready_tile.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/features/lap_timer/presentation/widgets/timer_track_hero.dart';
import 'package:orion/features/obd/presentation/obd_screen.dart';
import 'package:orion/features/settings/presentation/gps_source_settings_screen.dart';
import 'package:orion/features/shell/shell_tab.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/bluetooth/device_link.dart';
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
import 'package:orion/services/obd/obd_snapshot.dart';
import 'package:orion/services/screen/screen_providers.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_map.dart';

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
  String? id,
  String name = 'Club',
}) {
  return StoredTrackConfig(
    id: id ?? '$trackId-club',
    trackId: trackId,
    name: name,
    isDefault: id == null,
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

/// What the phone gives a session: one fix, stamped now, and then quiet.
Stream<PositionFix> _phoneFixes() => Stream<PositionFix>.multi(
  (MultiStreamController<PositionFix> out) => out.add(_fixNow()),
);

PositionFix _fixNow() =>
    PositionFix(position: _fix.position, timestamp: DateTime.now().toUtc());

/// Long enough for the getting-ready screen to see its signals, hold its checks
/// and hand over. Not `pumpAndSettle`: its dots never stop.
Future<void> _wait(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _stopSession(WidgetTester tester) async {
  final ProviderContainer container = ProviderScope.containerOf(
    tester.element(find.byType(LapTimerScreen, skipOffstage: false)),
  );
  await tester.runAsync(
    () => container.read(sessionRecorderProvider.notifier).stop(),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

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
  bool fakePreview = true,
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
    keyValueStore.setString(gpsSourcePreferenceKey, gpsSourcePreference.stored);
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
      roadMapTileSourceProvider.overrideWith(
        (Ref ref, Brightness brightness) => FakeMapTileSource(),
      ),
      linkServiceProvider.overrideWithValue(FakeLinkService()),
      recordingStoreProvider.overrideWithValue(
        recordingStore ?? FakeRecordingStore(),
      ),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(history)),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(
          state: availability,
          position: here,
          fixes: fixes ?? (hasFix ? _phoneFixes() : null),
        ),
      ),
      httpServiceProvider.overrideWithValue(
        // Offline for the device list: the pairing then stands as stored.
        http ??
            ScriptedHttpService(
              <Object?>[],
              routes: const <String, Object?>{
                ApiEndpoints.devices: NetworkFailure(),
              },
            ),
      ),
      screenWakeServiceProvider.overrideWithValue(FakeScreenWakeService()),
      // Without this the link-state stream reaches a platform channel and
      // the readiness tiles never resolve.
      bluetoothServiceProvider.overrideWithValue(bluetooth),
      if (fakePreview)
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
            isPersonalBest: true,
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
            isPersonalBest: true,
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

  testWidgets('nothing cuts the corners off the track and its layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(find.byType(TimerTrackHero), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TimerTrackHero),
        matching: find.byType(ClipRRect),
      ),
      findsNothing,
    );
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
    await _wait(tester);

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

  testWidgets('a denied permission is asked for again from the GPS tile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(availability: LocationAvailability.denied));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    final FakeLocationService service =
        container.read(locationServiceProvider) as FakeLocationService;

    await _tapGpsPermissionAction(tester, 'Allow location');

    expect(service.requestCount, 1);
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

  testWidgets('does not list recordings waiting to upload', (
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

    // They live in the Sessions list, where a driver looks for a drive. The
    // timer is for the next one.
    expect(find.text('Not yet uploaded'), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Discard'), findsNothing);
  });

  testWidgets('a bare phone reads as ready, not as a fault', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Phone GPS'), findsOneWidget);
    expect(find.text('Tap to pair'), findsOneWidget);
    // A driver with no hardware at all can drive. Nothing here is a problem.
    expect(
      tester.widget<RlButton>(find.byType(RlButton).last).onPressed,
      isNotNull,
    );
  });

  group('a track with more than one layout', () {
    const GeoPoint pits = GeoPoint(latitude: 20.87, longitude: -156.45);
    final StoredTrack twoWays = storedTrack(
      id: 'puunene',
      name: 'Puunene',
      center: pits,
      configs: <StoredTrackConfig>[
        _config(trackId: 'puunene'),
        _config(trackId: 'puunene', id: 'reverse', name: 'Reverse'),
      ],
    );

    String? timed(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen, skipOffstage: false)),
    ).read(selectedTrackConfigIdProvider);

    testWidgets('Start asks which one before timing a suggestion', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(withTrack: false, catalogue: <StoredTrack>[twoWays], here: pits),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start session'));
      await _wait(tester);

      expect(find.text('Which layout are you driving?'), findsOneWidget);
      expect(find.byType(PreflightScreen), findsNothing);
      await tester.tap(find.text('Reverse'));
      await _wait(tester);

      expect(timed(tester), 'reverse');
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(LapTimerScreen, skipOffstage: false)),
      );
      expect(container.read(sessionRecorderProvider).phase.isRecording, isTrue);
      await container.read(sessionRecorderProvider.notifier).stop();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('switching to it asks which one', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(catalogue: <StoredTrack>[twoWays], here: pits),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reverse'));
      await tester.pumpAndSettle();

      expect(timed(tester), 'reverse');
    });

    testWidgets('a layout picked from the timer is the one it times', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(overrideTrack: twoWays));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Puunene'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 layouts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reverse'));
      await tester.pumpAndSettle();

      expect(timed(tester), 'reverse');
    });
  });

  testWidgets('coming back to the app offers the track driven to', (
    WidgetTester tester,
  ) async {
    const GeoPoint home = GeoPoint(latitude: 21.3, longitude: -157.85);
    const GeoPoint pits = GeoPoint(latitude: 20.87, longitude: -156.45);
    await tester.pumpWidget(
      _host(
        catalogue: <StoredTrack>[
          storedTrack(
            id: 'puunene',
            name: 'Puunene',
            center: pits,
            configs: <StoredTrackConfig>[_config(trackId: 'puunene')],
          ),
        ],
        here: home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("You're at Puunene"), findsNothing);

    (ProviderScope.containerOf(
                  tester.element(find.byType(LapTimerScreen)),
                ).read(locationServiceProvider)
                as FakeLocationService)
            .position =
        pits;
    for (final AppLifecycleState state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text("You're at Puunene"), findsOneWidget);
  });

  group('with no location', () {
    const GeoPoint pits = GeoPoint(latitude: 39.1, longitude: -77.9);
    final StoredTrack summit = storedTrack(
      id: 'summit',
      name: 'Summit Point',
      center: pits,
      configs: <StoredTrackConfig>[_config()],
    );

    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(LapTimerScreen)));

    void locate(WidgetTester tester) =>
        (containerOf(tester).read(locationServiceProvider)
                    as FakeLocationService)
                .position =
            pits;

    testWidgets('deselecting explains itself and can look again', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(overrideTrack: summit));
      await tester.pumpAndSettle();
      await containerOf(
        tester,
      ).read(selectedTrackConfigIdProvider.notifier).clear();
      await tester.pumpAndSettle();

      expect(
        find.textContaining("Couldn't find your location"),
        findsOneWidget,
      );

      locate(tester);
      await tester.tap(find.text('Find nearest track'));
      await tester.pumpAndSettle();
      expect(find.text('Summit Point'), findsOneWidget);
    });

    testWidgets('the first GPS fix finds the nearest track by itself', (
      WidgetTester tester,
    ) async {
      final StreamController<PositionFix> fixes =
          StreamController<PositionFix>();
      addTearDown(fixes.close);
      await tester.pumpWidget(
        _host(
          withTrack: false,
          catalogue: <StoredTrack>[summit],
          fixes: fixes.stream,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No track selected'), findsOneWidget);

      locate(tester);
      fixes.add(_fix);
      await tester.pumpAndSettle();
      expect(find.text('Summit Point'), findsOneWidget);
    });
  });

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

  group('a device row opens its screen and starts nothing itself', () {
    Map<String, Object?> device(int type, String hardwareId) =>
        <String, Object?>{
          'id': 'device-1',
          'user_id': 'user-1',
          'device_type': type,
          'device_name': 'Mine',
          'mac_address': hardwareId,
        };

    FakeBluetoothService bluetoothOf(WidgetTester tester) =>
        ProviderScope.containerOf(
              tester.element(find.byType(LapTimerScreen)),
            ).read(bluetoothServiceProvider)
            as FakeBluetoothService;

    testWidgets('a disconnected RaceBox leads to its tab, where Connect is', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          pairedRaceBox: 'RACEBOX-123',
          http: ScriptedHttpService(<Object?>[
            <Object?>[device(1, 'RACEBOX-123')],
          ]),
        ),
      );
      await tester.pumpAndSettle();
      final FakeBluetoothService bluetooth = bluetoothOf(tester);
      final int attempts = bluetooth.connectRequests.length;

      await tester.tap(find.text('Tap to connect'));
      await tester.pumpAndSettle();
      expect(find.byType(GpsSourceSettingsScreen), findsOneWidget);
      expect(find.text('25 Hz · In use'), findsOneWidget);
      expect(bluetooth.connectRequests, hasLength(attempts));

      await tester.ensureVisible(find.text('Connect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(bluetooth.connectRequests, hasLength(attempts + 1));
      expect(bluetooth.connectRequests.last.hardwareId, 'RACEBOX-123');
    });

    testWidgets('no adapter leads to the empty OBD-II screen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(http: ScriptedHttpService(<Object?>[<Object?>[]])),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tap to pair'));
      await tester.pumpAndSettle();

      expect(find.byType(ObdScreen), findsOneWidget);
      expect(find.byType(PairingScreen), findsNothing);
      expect(find.byType(RlEmptyState), findsOneWidget);
    });
  });

  testWidgets('a GPS device that stays silent after Start may be off', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(pairedRaceBox: 'RACEBOX-123'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start session'));
    await _wait(tester);
    expect(find.textContaining('Is it switched on?'), findsNothing);

    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('Is it switched on?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await _wait(tester);
  });

  testWidgets('the free drive map follows the phone while the RaceBox rests', (
    WidgetTester tester,
  ) async {
    final StreamController<PositionFix> fixes =
        StreamController<PositionFix>.broadcast();
    addTearDown(fixes.close);
    await tester.pumpWidget(
      _host(
        pairedRaceBox: 'RACEBOX-123',
        fixes: fixes.stream,
        fakePreview: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    ).read(sessionTypeProvider.notifier).select(SessionType.freeDrive);
    await tester.pump(const Duration(milliseconds: 600));
    fixes.add(_fix);
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      tester.widget<RoadMap>(find.byType(RoadMap)).position,
      _fix.position,
    );
  });

  testWidgets('taking the phone is undone by choosing the RaceBox on the GPS '
      'screen', (WidgetTester tester) async {
    // The complaint: the sheet's choice outranked the GPS screen's, so the
    // RaceBox tab showed the phone's fix and tapping it changed nothing.
    final StreamController<PositionFix> fixes =
        StreamController<PositionFix>.broadcast();
    addTearDown(fixes.close);
    await tester.pumpWidget(
      _host(
        pairedRaceBox: 'RACEBOX-123',
        fixes: fixes.stream,
        http: ScriptedHttpService(<Object?>[
          <Object?>[
            <String, Object?>{
              'id': 'device-1',
              'user_id': 'user-1',
              'device_type': 1,
              'device_name': 'My RaceBox',
              'mac_address': 'RACEBOX-123',
            },
          ],
        ]),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen)),
    );
    Future<void> settle() async {
      // Not `pumpAndSettle`: a receiver still searching pulses its dot.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tester.tap(find.text('Start session'));
    await settle();
    await tester.tap(find.text('Use phone GPS'));
    await settle();
    expect(container.read(sessionReadinessProvider).gps.usesPhone, isTrue);
    await tester.tap(find.text('Cancel'));
    await settle();
    // For that session only: a receiver off today is wanted again tomorrow.
    expect(container.read(activeGpsDeviceProvider)?.hardwareId, 'RACEBOX-123');
    expect(
      container.read(keyValueStoreProvider).getString(gpsSourcePreferenceKey),
      isNull,
    );

    await container
        .read(gpsSourcePreferenceProvider.notifier)
        .set(GpsSourcePreference.phone);
    await settle();
    fixes.add(_fix);
    await settle();

    await tester.tap(find.byType(ReadyTile).first);
    await settle();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Remove device'), findsNothing);

    await tester.tap(find.text('RaceBox'));
    await settle();
    expect(find.text('Connected'), findsNothing);

    await tester.tap(find.text('Use RaceBox'));
    await settle();
    expect(container.read(activeGpsDeviceProvider)?.hardwareId, 'RACEBOX-123');
    expect(container.read(sessionReadinessProvider).gps.isReady, isFalse);
    expect(find.text('25 Hz · In use'), findsOneWidget);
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

  testWidgets('fits a small phone with large text', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Free drive'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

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

  group('getting ready', () {
    FakeBluetoothService bluetoothOf(WidgetTester tester) =>
        ProviderScope.containerOf(
              tester.element(find.byType(LapTimerScreen, skipOffstage: false)),
            ).read(bluetoothServiceProvider)
            as FakeBluetoothService;

    LapTimerState stateOf(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(LapTimerScreen, skipOffstage: false)),
    ).read(sessionRecorderProvider);

    final Finder stopwatch = find.byType(StopwatchScreen, skipOffstage: false);

    Future<void> open(WidgetTester tester, Widget host) async {
      await tester.pumpWidget(host);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Start session'));
      await _wait(tester);
    }

    testWidgets('no adapter means no row for one', (WidgetTester tester) async {
      await open(tester, _host(hasFix: false));
      expect(find.text('Getting ready'), findsOneWidget);
      expect(find.text('Phone GPS · No GPS fix yet'), findsOneWidget);
      expect(find.text('OBD-II'), findsNothing);
      expect(find.text('Start without OBD'), findsNothing);
      expect(find.text('Use phone GPS'), findsNothing);
    });

    testWidgets('a silent car is asked again until it answers', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(pairedObdAdapter: 'obd-1'));
      await tester.pump(const Duration(seconds: 1));
      final FakeBluetoothService bluetooth = bluetoothOf(tester)
        ..setLink('obd-1', DeviceLinkState.connected)
        ..setCarAnswers('obd-1', false);
      await tester.pump();
      await tester.pump();
      expect(find.text('Turn on the ignition'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(bluetooth.checkedCars, <String>['obd-1', 'obd-1']);

      // Answering: nothing more to ask while the driver stays here.
      bluetooth.setCarAnswers('obd-1', true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(bluetooth.checkedCars, hasLength(2));
    });

    testWidgets('a car still quiet after a while brings up the ignition', (
      WidgetTester tester,
    ) async {
      await open(tester, _host(pairedObdAdapter: 'obd-1'));
      bluetoothOf(tester)
        ..setLink('obd-1', DeviceLinkState.connected)
        ..setCarAnswers('obd-1', false);
      await tester.pump();
      expect(find.textContaining('Waiting for the car'), findsOneWidget);

      await tester.pump(const Duration(seconds: 11));
      expect(find.textContaining('Is the ignition on?'), findsOneWidget);
    });

    testWidgets('it waits for the car to answer, not just the adapter', (
      WidgetTester tester,
    ) async {
      await open(tester, _host(pairedObdAdapter: 'obd-1'));
      bluetoothOf(tester).setLink('obd-1', DeviceLinkState.connected);
      await _wait(tester);
      expect(find.text('Phone GPS · Receiving data'), findsOneWidget);
      expect(find.textContaining('Waiting for the car'), findsOneWidget);
      expect(stopwatch, findsNothing);
      expect(stateOf(tester).recordingId, isNull);

      bluetoothOf(tester).obdController.add(
        ObdSnapshot(
          values: const <String, double>{'RPM': 900},
          at: DateTime.now(),
        ),
      );
      await _wait(tester);
      expect(stopwatch, findsOneWidget);
      expect(stateOf(tester).phase, LapTimerPhase.armed);
      expect(bluetoothOf(tester).obdRequests, hasLength(1));
      await _stopSession(tester);
    });

    testWidgets('OBD can be skipped before GPS is there', (
      WidgetTester tester,
    ) async {
      final StreamController<PositionFix> fixes =
          StreamController<PositionFix>.broadcast();
      addTearDown(fixes.close);
      await open(tester, _host(pairedObdAdapter: 'obd-1', fixes: fixes.stream));
      await tester.tap(find.text('Start without OBD'));
      await _wait(tester);
      expect(find.textContaining('Skipped'), findsOneWidget);
      expect(stopwatch, findsNothing);

      fixes.add(_fixNow());
      await _wait(tester);
      expect(stopwatch, findsOneWidget);
      await _stopSession(tester);
    });

    testWidgets('a RaceBox that will not answer offers the phone', (
      WidgetTester tester,
    ) async {
      await open(tester, _host(pairedRaceBox: 'RACEBOX-123'));
      expect(stopwatch, findsNothing);

      await tester.tap(find.text('Use phone GPS'));
      await _wait(tester);
      expect(stopwatch, findsOneWidget);
      await _stopSession(tester);
    });

    testWidgets('a signal lost while the checks are up stops the hand-over', (
      WidgetTester tester,
    ) async {
      final StreamController<PositionFix> fixes =
          StreamController<PositionFix>.broadcast();
      await open(tester, _host(fixes: fixes.stream));
      fixes.add(_fixNow());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Phone GPS · Receiving data'), findsOneWidget);

      await fixes.close();
      await _wait(tester);
      expect(stopwatch, findsNothing);
    });

    testWidgets('a refused location is fixed from here', (
      WidgetTester tester,
    ) async {
      await open(tester, _host(availability: LocationAvailability.denied));
      (ProviderScope.containerOf(
                    tester.element(
                      find.byType(LapTimerScreen, skipOffstage: false),
                    ),
                  ).read(locationServiceProvider)
                  as FakeLocationService)
              .grantOnRequest =
          LocationAvailability.grantedWhileInUse;

      await tester.tap(find.text('Allow location'));
      await tester.pump(SessionRecorder.sourceRetryDelay);
      await _wait(tester);
      expect(stopwatch, findsOneWidget);
      await _stopSession(tester);
    });

    testWidgets('Bluetooth being off is named, with a way to fix it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(pairedObdAdapter: 'obd-1'));
      bluetoothOf(tester).availabilityResult = BluetoothAvailability.adapterOff;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Start session'));
      await _wait(tester);

      expect(
        find.text('Turn on Bluetooth on your phone, then try again.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Fix Bluetooth'));
      await _wait(tester);
      // Orion's page in Settings has no Bluetooth switch on it.
      expect(find.text('Open settings'), findsNothing);
      expect(find.text('Close'), findsOneWidget);
    });

    testWidgets('a refused Bluetooth permission is not called off', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(pairedObdAdapter: 'obd-1'));
      bluetoothOf(tester).availabilityResult =
          BluetoothAvailability.deniedForever;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Start session'));
      await _wait(tester);

      expect(find.text('Let Orion use Bluetooth in Settings.'), findsOneWidget);
      await tester.tap(find.text('Fix Bluetooth'));
      await _wait(tester);
      await tester.tap(find.text('Open settings'));
      expect(bluetoothOf(tester).openSettingsCount, 1);
    });

    testWidgets('Cancel goes back, records nothing, and Start works again', (
      WidgetTester tester,
    ) async {
      await open(tester, _host(pairedObdAdapter: 'obd-1'));
      await tester.tap(find.text('Cancel'));
      await _wait(tester);
      expect(find.text('Getting ready'), findsNothing);
      expect(stateOf(tester), const LapTimerState());

      await tester.tap(find.text('Start session'));
      await _wait(tester);
      await tester.tap(find.text('Start without OBD'));
      await _wait(tester);
      expect(stopwatch, findsOneWidget);
      await _stopSession(tester);
    });

    for (final bool dark in <bool>[false, true]) {
      testWidgets('fits a small phone with large text, dark: $dark', (
        WidgetTester tester,
      ) async {
        tester.view
          ..physicalSize = const Size(320, 568)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          _host(pairedRaceBox: 'RB', pairedObdAdapter: 'obd-1', dark: dark),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        tester.takeException(); // The timer behind it is not what is measured.
        await tester.tap(find.text('Start session'));
        await _wait(tester);
        expect(find.text('Start without OBD'), findsOneWidget);
        expect(find.text('GPS').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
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
      expect(find.text('Start session'), findsOneWidget);
      // Both devices are still there to check, over the map.
      expect(find.byType(ReadyTile), findsNWidgets(2));
      expect(find.byType(RlMap), findsOneWidget);
      expect(find.text('OpenFreeMap').hitTestable(), findsOneWidget);
    });

    testWidgets('a phone that does not know where it is still starts', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(hasFix: false));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Free drive'));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(RlMap), findsNothing);
      expect(find.text('Start session').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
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
      await _wait(tester);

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
      await _wait(tester);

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
