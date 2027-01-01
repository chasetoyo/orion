import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/measured_acceleration.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/settings/application/pause_when_stopped_controller.dart';
import 'package:orion/services/analytics/analytics_event.dart';
import 'package:orion/services/analytics/analytics_providers.dart';
import 'package:orion/services/api/models/api_device.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/bluetooth_service.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_recording_store.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';
import 'package:orion/services/obd/obd_collector.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/obd/obd_snapshot.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';
import 'package:orion/services/telemetry/telemetry_providers.dart';
import 'package:orion/services/telemetry/telemetry_source.dart';

import '../support/fake_bluetooth_service.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_reporting.dart';
import '../support/fake_track_store.dart';

/// The gate the synthetic car drives through, on the prime meridian.
const GeoSegment gate = GeoSegment(
  a: GeoPoint(latitude: -0.002, longitude: 0),
  b: GeoPoint(latitude: 0.002, longitude: 0),
);

/// Wide enough that the whole synthetic lap stays inside unless a test
/// deliberately drives out of it.
const GeoBounds circuit = GeoBounds(
  south: -0.01,
  north: 0.01,
  west: -0.01,
  east: 0.01,
);

final DateTime origin = DateTime.utc(2026, 7, 26, 12);

PositionFix fixAt({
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

/// A pass through the gate at exactly [crossesAt] seconds, then a loop back
/// round to the west ready for the next one.
///
/// A lap time is the gap between two consecutive crossings, so tests state
/// the crossing times and the expected laps fall straight out of them. The
/// two fixes either side of the gate are symmetric, which puts the
/// interpolated crossing exactly on [crossesAt].
///
/// The loop-back runs south so it never re-crosses the gate segment — a real
/// circuit passes start/finish once a lap, not twice.
List<PositionFix> passAt(double crossesAt) {
  return <PositionFix>[
    fixAt(lng: -0.001, seconds: crossesAt - 1),
    fixAt(lng: 0.001, seconds: crossesAt + 1),
    fixAt(lng: 0.003, lat: -0.005, seconds: crossesAt + 4),
    fixAt(lng: -0.003, lat: -0.005, seconds: crossesAt + 8),
  ];
}

void main() {
  late AppDatabase database;
  late RecordingStore store;
  late StreamController<PositionFix> fixes;

  setUp(() {
    database = AppDatabase.memory();
    store = DriftRecordingStore(database);
    fixes = StreamController<PositionFix>.broadcast();
    addTearDown(database.close);
    addTearDown(fixes.close);
  });

  ProviderContainer containerWith({
    LocationAvailability availability = LocationAvailability.grantedAlways,
    FakeBluetoothService? bluetooth,
    String? pairedRaceBox,
    FakeAnalytics? analytics,
  }) {
    final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
    if (pairedRaceBox != null) {
      prefs.setString(pairedRaceBoxKey, pairedRaceBox);
    }
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        recordingStoreProvider.overrideWithValue(store),
        analyticsProvider.overrideWithValue(analytics ?? FakeAnalytics()),
        keyValueStoreProvider.overrideWithValue(prefs),
        bluetoothServiceProvider.overrideWithValue(
          bluetooth ?? FakeBluetoothService(),
        ),
        locationServiceProvider.overrideWithValue(
          FakeLocationService(state: availability, fixes: fixes.stream),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Pushes fixes through the stream and lets the recorder's async work
  /// settle between each one.
  Future<void> drive(List<PositionFix> route) async {
    for (final PositionFix fix in route) {
      fixes.add(fix);
      await Future<void>.delayed(Duration.zero);
    }
  }

  const LapTimerSetup setup = LapTimerSetup(
    trackConfigId: 'summit-point-club',
    startLine: gate,
    bounds: circuit,
  );

  group('pausing while stopped', () {
    /// Standing at [lng], reporting twice a second.
    List<PositionFix> parked(
      double from,
      double to, {
      double lng = -0.003,
      double lat = -0.005,
    }) => <PositionFix>[
      for (double s = from; s <= to; s += 0.5)
        fixAt(lng: lng, lat: lat, seconds: s, speedMph: 0.4),
    ];

    Future<ProviderContainer> started({LapTimerSetup on = setup}) async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(on, now: origin);
      return container;
    }

    LapTimerState stateOf(ProviderContainer container) =>
        container.read(sessionRecorderProvider);

    test('pauses after ten seconds, and resumes when the car drives', () async {
      final ProviderContainer container = await started();
      await drive(passAt(5));
      await drive(parked(14, 23.5));
      expect(stateOf(container).isPaused, isFalse);

      await drive(parked(24, 100));
      final LapTimerState paused = stateOf(container);
      expect(paused.isPaused, isTrue);
      expect(paused.phase, LapTimerPhase.running);
      // Frozen where it paused, whatever the time is now.
      expect(
        paused.sessionLength(origin.add(const Duration(minutes: 9))),
        const Duration(seconds: 24),
      );

      await drive(<PositionFix>[
        fixAt(lng: -0.0028, lat: -0.005, seconds: 124, speedMph: 12),
      ]);
      final LapTimerState resumed = stateOf(container);
      expect(resumed.isPaused, isFalse);
      expect(
        resumed.sessionLength(origin.add(const Duration(seconds: 130))),
        const Duration(seconds: 30),
      );
    });

    test('records nothing of the stop, but times the lap through it', () async {
      final ProviderContainer container = await started();
      await drive(passAt(5));
      await drive(parked(14, 100));
      await drive(passAt(125));
      await container.read(sessionRecorderProvider.notifier).stop();

      final LapTimerState state = stateOf(container);
      expect(state.lastLap!.milliseconds, 120000);

      final List<RecordedSample> samples = await store.samplesFor(
        state.recordingId!,
      );
      final Iterable<double> times = samples.map(
        (RecordedSample sample) => sample.elapsedS,
      );
      expect(times.where((double s) => s >= 24 && s < 124), isEmpty);
      expect(times, contains(23.5));
      expect(times, contains(124));
    });

    test('waiting on the grid is not a stop', () async {
      final ProviderContainer container = await started();
      await drive(parked(1, 60));
      expect(stateOf(container).isPaused, isFalse);
    });

    test('pulling away over the line starts the lap', () async {
      final ProviderContainer container = await started();
      await drive(<PositionFix>[fixAt(lng: -0.003, seconds: 1)]);
      await drive(parked(2, 40, lng: -0.00005, lat: 0));
      expect(stateOf(container).isPaused, isTrue);

      await drive(<PositionFix>[
        fixAt(lng: 0.00005, seconds: 41, speedMph: 20),
      ]);
      expect(stateOf(container).currentLapNumber, 1);
    });

    test('time parked outside the track does not end the session', () async {
      final ProviderContainer container = await started();
      await drive(<PositionFix>[fixAt(lng: 0.02, seconds: 1)]);
      await drive(parked(2, 400, lng: 0.02, lat: 0));
      expect(stateOf(container).isPaused, isTrue);

      await drive(<PositionFix>[fixAt(lng: 0.021, seconds: 401)]);
      expect(stateOf(container).phase.isRecording, isTrue);

      // Driving away from it still does.
      await drive(<PositionFix>[fixAt(lng: 0.05, seconds: 490)]);
      expect(stateOf(container).phase, LapTimerPhase.finished);
    });

    test('a phone that goes quiet when it stops still pauses', () {
      fakeAsync((FakeAsync async) {
        store = FakeRecordingStore();
        final ProviderContainer container = containerWith();
        unawaited(
          container
              .read(sessionRecorderProvider.notifier)
              .start(setup, now: origin),
        );
        async.flushMicrotasks();
        for (final PositionFix fix in <PositionFix>[
          fixAt(lng: -0.003, seconds: 1),
          fixAt(lng: -0.0029, seconds: 2, speedMph: 1),
        ]) {
          fixes.add(fix);
          async.flushMicrotasks();
        }

        async.elapse(const Duration(seconds: 9));
        expect(stateOf(container).isPaused, isFalse);
        async.elapse(const Duration(seconds: 1));
        expect(stateOf(container).isPaused, isTrue);
      });
    });

    test(
      'a car whose speed is missing is not taken for a stopped one',
      () async {
        final ProviderContainer container = await started();
        await drive(<PositionFix>[
          for (int s = 1; s < 40; s++)
            fixAt(
              lng: -0.008 + s * 0.0001,
              lat: -0.005,
              seconds: s.toDouble(),
              speedMph: 0,
            ),
        ]);
        expect(stateOf(container).isPaused, isFalse);
      },
    );

    test('never with the setting off, and never on a free drive', () async {
      final ProviderContainer off = containerWith();
      await off.read(pauseWhenStoppedProvider.notifier).set(enabled: false);
      await off
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      final ProviderContainer free = await started(
        on: const LapTimerSetup.untimed(sessionType: SessionType.freeDrive),
      );

      await drive(passAt(5));
      await drive(parked(14, 60));
      expect(stateOf(off).isPaused, isFalse);
      expect(stateOf(free).isPaused, isFalse);
    });
  });

  group('arming', () {
    test('starts the out-lap and waits for a fix', () async {
      final ProviderContainer container = containerWith();

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.awaitingFix);
      expect(state.currentLapNumber, 0, reason: 'the out-lap is lap 0');
      expect(state.recordingId, isNotNull);
      expect(await store.recordingById(state.recordingId!), isNotNull);
    });

    test('refuses to start without location permission', () async {
      final ProviderContainer container = containerWith(
        availability: LocationAvailability.denied,
      );

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.idle);
      expect(state.failure, isA<PermissionFailure>());
      expect(state.recordingId, isNull);
    });

    test('the first fix moves it out of awaitingFix', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);

      expect(
        container.read(sessionRecorderProvider).phase,
        LapTimerPhase.armed,
      );
    });

    test('the GPS link goes live on the first fix, and lost when the source '
        'ends', () async {
      // A RaceBox that goes flat on the back straight ends its stream and does
      // not come back. Before this the phase stayed exactly where it was —
      // running, timing a lap that would never close — and nothing on the
      // screen said the receiver had stopped talking.
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      expect(
        container.read(sessionRecorderProvider).gpsLink,
        GpsLinkState.acquiring,
      );

      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);
      expect(
        container.read(sessionRecorderProvider).gpsLink,
        GpsLinkState.live,
      );

      await fixes.close();
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(sessionRecorderProvider).gpsLink,
        GpsLinkState.lost,
      );
    });

    test('starting twice is a no-op', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      final String? first = container.read(sessionRecorderProvider).recordingId;
      await recorder.start(setup, now: origin);

      expect(container.read(sessionRecorderProvider).recordingId, first);
    });
  });

  group('timing', () {
    test(
      'the first crossing starts lap 1 without reporting a lap time',
      () async {
        final ProviderContainer container = containerWith();
        await container
            .read(sessionRecorderProvider.notifier)
            .start(setup, now: origin);

        await drive(passAt(10));

        final LapTimerState state = container.read(sessionRecorderProvider);
        expect(state.phase, LapTimerPhase.running);
        expect(state.currentLapNumber, 1);
        // The out-lap began when the driver pressed go, not at a line, so it
        // has no time worth reporting.
        expect(state.lastLap, isNull);
        expect(state.bestLap, isNull);
      },
    );

    test('an out-lap on a 25 Hz receiver reaches lap 1', () async {
      // The shape of a real track day: rolling out of the paddock, joining
      // past the line, and only then coming round to it. Sampled at 25 Hz
      // rather than the 1 Hz the tests above use, because that is what an
      // external logger delivers and it is where the timing went wrong in the
      // field — twenty-five fixes a second only differ from one another below
      // the second, so a source that rounded them to whole seconds made the
      // pair straddling the line look like a duplicate and the stopwatch sat
      // on the out-lap for the whole session.
      List<PositionFix> sweepAcross({required double from}) {
        return <PositionFix>[
          for (int i = 0; i < 25; i++)
            fixAt(lng: -0.001 + i * 0.00008, seconds: from + i * 0.04),
        ];
      }

      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      // Out of the paddock, south of the gate and never touching it.
      await drive(<PositionFix>[
        fixAt(lng: -0.003, lat: -0.005, seconds: 1),
        fixAt(lng: 0.003, lat: -0.005, seconds: 5),
      ]);

      final LapTimerState outLap = container.read(sessionRecorderProvider);
      expect(outLap.phase, LapTimerPhase.armed);
      expect(outLap.currentLapNumber, 0);

      await drive(sweepAcross(from: 10));

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.running);
      expect(state.currentLapNumber, 1);
      expect(state.lastLap, isNull);
    });

    test('a completed lap is timed from crossing to crossing', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.currentLapNumber, 2);
      expect(state.completedLaps, 1);
      // Both crossings are interpolated halfway between fixes ten seconds
      // apart, so the lap is exactly the 40 s between them.
      expect(state.lastLap!.milliseconds, closeTo(40000, 200));
      expect(state.bestLap!.milliseconds, state.lastLap!.milliseconds);
    });

    test('the best lap only improves', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));
      final int firstBest = container
          .read(sessionRecorderProvider)
          .bestLap!
          .milliseconds;

      // A slower lap: 60 s rather than 40.
      await drive(passAt(110));

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.lastLap!.milliseconds, greaterThan(firstBest));
      expect(state.bestLap!.milliseconds, firstBest);
    });

    test(
      'the live delta is measured against the best lap, not the last',
      () async {
        final ProviderContainer container = containerWith();
        await container
            .read(sessionRecorderProvider.notifier)
            .start(setup, now: origin);

        // A 40 s lap, then a 60 s one. The slow lap is the most recent, and the
        // quick one is the record.
        await drive(passAt(10));
        await drive(passAt(50));
        await drive(passAt(110));

        // Lap 3, at the record's pace: 39 s to the same point the best lap
        // reached in 39 s, and the slow lap in 59.
        await drive(<PositionFix>[fixAt(lng: -0.001, seconds: 149)]);

        final Duration delta = container
            .read(sessionRecorderProvider)
            .liveDelta!;
        expect(
          delta.inMilliseconds,
          closeTo(0, 500),
          reason: 'against the previous lap this would read 20 s ahead',
        );
      },
    );

    test(
      'projectedDelta moves between fixes, dead-reckoned from the last one',
      () async {
        final ProviderContainer container = containerWith();
        final SessionRecorder recorder = container.read(
          sessionRecorderProvider.notifier,
        );
        await recorder.start(setup, now: origin);

        // A 40 s best lap (closes lap 1 and becomes the reference), then
        // lap 2 running dead level with it — same shape as the delta test
        // above, just watched between fixes instead of at one.
        await drive(passAt(10));
        await drive(passAt(50));
        await drive(<PositionFix>[fixAt(lng: -0.001, seconds: 89)]);

        final Duration atTheFix = recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 89)),
          useAllTimeBest: false,
        )!;
        expect(atTheFix.inMilliseconds, closeTo(0, 500));

        // Half a second on with no new fix: the car is assumed to have kept
        // going at its last known speed, so the projection should have moved
        // — this is the whole point, a number that isn't stuck between GPS
        // updates.
        final Duration halfASecondLater = recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 89, milliseconds: 500)),
          useAllTimeBest: false,
        )!;
        expect(halfASecondLater, isNot(atTheFix));
      },
    );

    test(
      'projectedDelta stops extrapolating once a fix has gone stale',
      () async {
        final ProviderContainer container = containerWith();
        final SessionRecorder recorder = container.read(
          sessionRecorderProvider.notifier,
        );
        await recorder.start(setup, now: origin);

        await drive(passAt(10));
        await drive(passAt(50));
        await drive(<PositionFix>[fixAt(lng: -0.001, seconds: 89)]);

        final Duration atThreeSeconds = recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 92)),
          useAllTimeBest: false,
        )!;
        final Duration atTenSeconds = recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 99)),
          useAllTimeBest: false,
        )!;

        // Both are clamped to the same cap past the last fix, so a receiver
        // that has actually gone quiet stops inventing distance rather than
        // reporting an ever-growing lead.
        expect(atTenSeconds, atThreeSeconds);
      },
    );

    test('projectedDelta is null before any lap has a reference', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      // Still on the out-lap — nothing to chase yet.
      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);
      expect(
        recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 1, milliseconds: 200)),
          useAllTimeBest: false,
        ),
        isNull,
      );

      // Lap 1 is running, but it is the only lap driven — the session-best
      // reference does not exist until a lap has actually closed.
      await drive(passAt(10));
      await drive(<PositionFix>[fixAt(lng: -0.001, seconds: 30)]);
      expect(
        recorder.projectedDelta(
          now: origin.add(const Duration(seconds: 30, milliseconds: 200)),
          useAllTimeBest: false,
        ),
        isNull,
      );
    });

    test('a faster lap becomes the session best and stamps when', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      // 60 s, then a 40 s lap that takes the record.
      await drive(passAt(10));
      await drive(passAt(70));
      final DateTime? firstStamp = container
          .read(sessionRecorderProvider)
          .sessionBestSetAt;

      await drive(passAt(110));

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.bestLap!.milliseconds, closeTo(40000, 200));
      expect(state.sessionBestSetAt, isNot(firstStamp));
    });
  });

  // The device is the only thing that can tell "crossed the line" from
  // "stopped recording", so these rows are what stop Perseus reconstructing
  // lap bounds from sample timestamps — short by the gap between laps, and
  // wrong about the in-lap in a way that writes a personal best.
  group('lap timing written down', () {
    test('the out-lap opens with the session', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedLap> laps = await store.lapsFor(id);

      expect(laps, hasLength(1));
      expect(laps.single.lapNumber, 0);
      expect(laps.single.startedAt, origin);
      // Nothing has crossed the line, so nothing is closed.
      expect(laps.single.isClosed, isFalse);
    });

    test('counts the session once, with its finished laps', () async {
      final FakeAnalytics analytics = FakeAnalytics();
      final ProviderContainer container = containerWith(analytics: analytics);
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);
      await drive(passAt(10));
      await drive(passAt(50));
      await recorder.stop();
      await recorder.stop();

      expect(analytics.events.map((AnalyticsEvent e) => e.name), <String>[
        'session_started',
        'session_finished',
      ]);
      expect(analytics.events.last.parameters, <String, Object>{
        'session_type': 'circuit',
        'gps_source': 'phone',
        'laps': 1,
        'minutes': 0,
        'had_obd': 'false',
      });
    });

    test('a crossing closes one lap and opens the next', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedLap> laps = await store.lapsFor(id);

      expect(laps.map((RecordedLap l) => l.lapNumber), <int>[0, 1, 2]);
      // The out-lap runs from arming to the first crossing, and every lap
      // after it from one crossing to the next — so each lap starts exactly
      // where the one before it ended, with no gap for the server to lose.
      expect(laps[0].startedAt, origin);
      expect(laps[0].endedAt, laps[1].startedAt);
      expect(laps[1].endedAt, laps[2].startedAt);
    });

    test('the stored duration is the one the driver was shown', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));
      await recorder.stop();

      final LapTimerState state = container.read(sessionRecorderProvider);
      final List<RecordedLap> laps = await store.lapsFor(state.recordingId!);

      // To the millisecond, not close to it. The number on the phone and the
      // number in the payload are the same subtraction, and a driver whose
      // API disagrees with their own lap times has no reason to trust either.
      expect(laps[1].durationMs, state.lastLap!.milliseconds);
    });

    test('stopping mid-lap leaves the in-lap open', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));
      // Peels off into the pits: fixes continue, but the line is never
      // reached again.
      await drive(<PositionFix>[
        fixAt(lng: -0.002, seconds: 60),
        fixAt(lng: -0.003, seconds: 62),
      ]);
      await recorder.stop();

      final List<RecordedLap> laps = await store.lapsFor(
        container.read(sessionRecorderProvider).recordingId!,
      );

      // This is the whole point. The server would close lap 2 from its own
      // samples, producing a time shorter than any real lap — which sails
      // past an outlier fence that only has an upper bound and becomes the
      // benchmark for every later session here.
      expect(laps.last.lapNumber, 2);
      expect(laps.last.endedAt, isNull);
      expect(laps.last.durationMs, isNull);
      // …and exactly one lap is open, the last.
      expect(laps.where((RecordedLap l) => !l.isClosed), hasLength(1));
    });

    test('laps survive a session the app died inside', () async {
      // No stop(), which is what a crash looks like from here: the laps that
      // were finished still have exact times, and the one that was running
      // is honestly unclosed.
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      await drive(passAt(10));
      await drive(passAt(50));

      final List<RecordedLap> laps = await store.lapsFor(
        container.read(sessionRecorderProvider).recordingId!,
      );

      expect(laps.where((RecordedLap l) => l.isClosed), hasLength(2));
      expect(laps.last.isClosed, isFalse);
    });

    test('an untimed session records one open lap 0', () async {
      const LapTimerSetup freeDrive = LapTimerSetup.untimed(
        sessionType: SessionType.freeDrive,
      );
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(freeDrive, now: origin);
      await drive(passAt(10));
      await recorder.stop();

      final List<RecordedLap> laps = await store.lapsFor(
        container.read(sessionRecorderProvider).recordingId!,
      );

      // A free drive has no line to cross, so its one lap never closes —
      // which is true, and is what the server already does with lap 0.
      expect(laps, hasLength(1));
      expect(laps.single.lapNumber, 0);
      expect(laps.single.isClosed, isFalse);
    });
  });

  group('recording', () {
    test('samples are written with the lap they belong to', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      await drive(passAt(10));
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);

      expect(samples, isNotEmpty);
      // The approach to the line is the out-lap; everything after it is lap 1.
      expect(samples.first.lapNumber, 0);
      expect(samples.last.lapNumber, 1);
    });

    test('no sample carries an elapsed_s of exactly zero', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      // A fix arriving in the same instant the session started.
      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 0)]);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);

      // Go's `binding:"required"` on a float64 rejects the zero value and
      // fails the whole upload with an opaque 400.
      expect(samples, isNotEmpty);
      for (final RecordedSample sample in samples) {
        expect(sample.elapsedS, greaterThan(0));
      }
    });

    for (final (double seconds, LapTimerPhase phase, GpsLinkState link)
        in <(double, LapTimerPhase, GpsLinkState)>[
          // What iOS sends a parked phone when the preview hands over, and
          // then nothing until it moves.
          (-0.784, LapTimerPhase.armed, GpsLinkState.live),
          // Wherever the last drive ended says nothing about GPS now.
          (-3600, LapTimerPhase.awaitingFix, GpsLinkState.acquiring),
        ]) {
      test('a lone fix from $seconds s leaves the session $phase', () async {
        final ProviderContainer container = containerWith();
        await container
            .read(sessionRecorderProvider.notifier)
            .start(setup, now: origin);

        await drive(<PositionFix>[fixAt(lng: -0.004, seconds: seconds)]);

        final LapTimerState state = container.read(sessionRecorderProvider);
        expect(state.phase, phase);
        expect(state.gpsLink, link);
        expect(state.sampleCount, 0);
        // The map has somewhere to open, though the fix isn't recorded.
        expect(state.position, link == GpsLinkState.live ? isNotNull : isNull);
      });
    }

    test('a fix predating the session start is discarded', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      // A cached fix, delivered late but describing an earlier moment.
      await drive(<PositionFix>[
        PositionFix(
          position: const GeoPoint(latitude: 0, longitude: -0.004),
          timestamp: origin.subtract(const Duration(minutes: 5)),
          speedMph: 0,
          accuracyM: 4,
        ),
      ]);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      expect(await store.samplesFor(id), isEmpty);
      expect(container.read(sessionRecorderProvider).sampleCount, 0);
    });

    test(
      'stopping flushes what is buffered and closes the recording',
      () async {
        final ProviderContainer container = containerWith();
        final SessionRecorder recorder = container.read(
          sessionRecorderProvider.notifier,
        );
        await recorder.start(setup, now: origin);
        await drive(passAt(10));
        await drive(passAt(50));

        final String id = container.read(sessionRecorderProvider).recordingId!;
        await recorder.stop();

        final RecordedSession? recording = await store.recordingById(id);
        expect(
          container.read(sessionRecorderProvider).phase,
          LapTimerPhase.finished,
        );
        expect(recording!.uploadState, RecordingUploadState.pending);
        expect(recording.endedAt, isNotNull);
        // Fewer than the flush threshold, so these only reached disk because
        // stopping forced a flush.
        expect(recording.sampleCount, greaterThan(0));
      },
    );

    test('fixes after stopping are ignored', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);
      await drive(passAt(10));
      final String id = container.read(sessionRecorderProvider).recordingId!;
      await recorder.stop();
      final int before = (await store.samplesFor(id)).length;

      await drive(<PositionFix>[fixAt(lng: 0.005, seconds: 100)]);

      expect(await store.samplesFor(id), hasLength(before));
    });
  });

  group('bounds', () {
    test('leaving briefly flags but does not end the session', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await drive(passAt(10));

      // Outside, but only for a moment — a wrong turn, or a lap run wide.
      await drive(<PositionFix>[
        fixAt(lng: 0.05, seconds: 45),
        fixAt(lng: 0.001, seconds: 60),
      ]);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.running);
      expect(state.isOutsideBounds, isFalse);
    });

    test('staying out past the grace period ends the session', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await drive(passAt(10));

      await drive(<PositionFix>[
        fixAt(lng: 0.05, seconds: 45),
        fixAt(lng: 0.06, seconds: 100),
        fixAt(lng: 0.07, seconds: 200),
      ]);

      expect(
        container.read(sessionRecorderProvider).phase,
        LapTimerPhase.finished,
      );
    });

    test('a config with no bounds never ends itself', () async {
      final ProviderContainer container = containerWith();
      await container
          .read(sessionRecorderProvider.notifier)
          .start(
            const LapTimerSetup(trackConfigId: 'no-geometry', startLine: gate),
            now: origin,
          );

      await drive(<PositionFix>[
        fixAt(lng: 0.05, seconds: 1),
        fixAt(lng: 5, seconds: 500),
      ]);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase.isRecording, isTrue);
      expect(state.isOutsideBounds, isFalse);
    });
  });

  group('telemetry source', () {
    /// A RaceBox fix: measured load, and enough position to cross the gate.
    PositionFix measuredFixAt({
      required double lng,
      required double seconds,
      required MeasuredAcceleration acceleration,
    }) {
      return PositionFix(
        position: GeoPoint(latitude: 0, longitude: lng),
        timestamp: origin.add(Duration(microseconds: (seconds * 1e6).round())),
        speedMph: 80,
        accuracyM: 1,
        heading: 90,
        acceleration: acceleration,
      );
    }

    test('a paired RaceBox records instead of the phone', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..gpsFixes_ = <PositionFix>[
          measuredFixAt(
            lng: -0.004,
            seconds: 1,
            acceleration: const MeasuredAcceleration(
              longitudinalG: -0.9,
              lateralG: 0.4,
              verticalG: 1.1,
            ),
          ),
        ];
      final ProviderContainer container = containerWith(
        bluetooth: bluetooth,
        pairedRaceBox: 'RB-123456',
      );
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      await Future<void>.delayed(Duration.zero);
      await recorder.stop();

      expect(bluetooth.gpsRequests, <({String hardwareId, ApiDeviceType type})>[
        (hardwareId: 'RB-123456', type: ApiDeviceType.raceBoxMini),
      ]);
      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);
      expect(samples, hasLength(1));
    });

    test('measured load is recorded, never re-derived', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..gpsFixes_ = <PositionFix>[
          measuredFixAt(
            lng: -0.004,
            seconds: 1,
            acceleration: const MeasuredAcceleration(
              longitudinalG: -0.9,
              lateralG: 0.4,
              verticalG: 1.1,
            ),
          ),
          // A second fix: with a phone source this is where differentiation
          // would kick in and overwrite the sensor's own numbers.
          measuredFixAt(
            lng: -0.003,
            seconds: 2,
            acceleration: const MeasuredAcceleration(
              longitudinalG: 0.25,
              lateralG: -0.75,
              verticalG: 0.9,
            ),
          ),
        ];
      final ProviderContainer container = containerWith(
        bluetooth: bluetooth,
        pairedRaceBox: 'RB-123456',
      );
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      await Future<void>.delayed(Duration.zero);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);

      expect(samples, hasLength(2));
      expect(samples.last.accelX, closeTo(0.25, 1e-9));
      expect(samples.last.accelY, closeTo(-0.75, 1e-9));
      // Without a measured value this axis is a flat 1, so a real reading is
      // the only thing that can produce 0.9.
      expect(samples.last.accelZ, closeTo(0.9, 1e-9));
    });

    test('a dropped link leaves a gap rather than falling back', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..gpsFixes_ = <PositionFix>[
          measuredFixAt(
            lng: -0.004,
            seconds: 1,
            acceleration: const MeasuredAcceleration(
              longitudinalG: 0,
              lateralG: 0,
              verticalG: 1,
            ),
          ),
        ];
      final ProviderContainer container = containerWith(
        bluetooth: bluetooth,
        pairedRaceBox: 'RB-123456',
      );
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      // The fake's stream closes after its last fix, which is how a RaceBox
      // going out of range looks from here.
      await Future<void>.delayed(Duration.zero);

      // The phone keeps producing fixes throughout, and none of them may be
      // recorded: half a session at 1 Hz with derived load would be a second,
      // incompatible file glued onto the first.
      await drive(passAt(10));
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);
      expect(samples, hasLength(1));
      expect(container.read(sessionRecorderProvider).sampleCount, 1);
    });

    test('a RaceBox that never answers surfaces its failure', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..gpsFailure = const BluetoothFailure(
          BluetoothFailureReason.connectionFailed,
        );
      final ProviderContainer container = containerWith(
        bluetooth: bluetooth,
        pairedRaceBox: 'RB-123456',
      );

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await Future<void>.delayed(Duration.zero);

      final LapTimerState state = container.read(sessionRecorderProvider);
      // Copy the driver can act on — "the box isn't there" — rather than a
      // timer that silently never arms.
      expect(state.failure, isA<BluetoothFailure>());
    });

    group('a link that drops', () {
      /// Starts a session whose RaceBox link is a new controller on each open.
      (ProviderContainer, List<StreamController<PositionFix>>) startSession(
        FakeAsync async,
      ) {
        // Drift does its work outside the fake clock.
        store = FakeRecordingStore();
        final List<StreamController<PositionFix>> links =
            <StreamController<PositionFix>>[];
        final ProviderContainer container = containerWith(
          pairedRaceBox: 'RB-123456',
          bluetooth: FakeBluetoothService()
            ..gpsOpen = () {
              links.add(StreamController<PositionFix>());
              return links.last.stream;
            },
        );
        unawaited(
          container
              .read(sessionRecorderProvider.notifier)
              .start(setup, now: origin),
        );
        async.flushMicrotasks();
        return (container, links);
      }

      test('is asked for again, and recording carries on', () {
        fakeAsync((FakeAsync async) {
          final (
            ProviderContainer container,
            List<StreamController<PositionFix>> links,
          ) = startSession(
            async,
          );
          links.single.add(fixAt(lng: -0.004, seconds: 1));
          async.flushMicrotasks();

          links.single.addError(
            const BluetoothFailure(BluetoothFailureReason.connectionFailed),
          );
          unawaited(links.single.close());
          async.flushMicrotasks();
          expect(
            container.read(sessionRecorderProvider).gpsLink,
            GpsLinkState.lost,
          );

          async.elapse(SessionRecorder.sourceRetryDelay);
          expect(links, hasLength(2));
          links.last.add(fixAt(lng: -0.003, seconds: 9));
          async.flushMicrotasks();

          final LapTimerState state = container.read(sessionRecorderProvider);
          expect(state.gpsLink, GpsLinkState.live);
          expect(state.failure, isNull);
          expect(state.sampleCount, 2);
        });
      });

      test('across the line does not invent a crossing', () {
        fakeAsync((FakeAsync async) {
          final (
            ProviderContainer container,
            List<StreamController<PositionFix>> links,
          ) = startSession(
            async,
          );
          links.single.add(fixAt(lng: -0.001, seconds: 1));
          async.flushMicrotasks();
          unawaited(links.single.close());
          async.elapse(SessionRecorder.sourceRetryDelay);

          links.last.add(fixAt(lng: 0.001, seconds: 60));
          async.flushMicrotasks();

          expect(container.read(sessionRecorderProvider).sampleCount, 2);
          expect(container.read(sessionRecorderProvider).currentLapNumber, 0);
        });
      });

      test('is left alone once the session stops', () {
        fakeAsync((FakeAsync async) {
          final (
            ProviderContainer container,
            List<StreamController<PositionFix>> links,
          ) = startSession(
            async,
          );
          unawaited(links.single.close());
          async.flushMicrotasks();
          unawaited(container.read(sessionRecorderProvider.notifier).stop());
          async.elapse(SessionRecorder.sourceRetryDelay * 5);

          expect(links, hasLength(1));
        });
      });
    });

    test('a radio that is off refuses to start at all', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService(
        availabilityResult: BluetoothAvailability.adapterOff,
      );
      final ProviderContainer container = containerWith(
        bluetooth: bluetooth,
        pairedRaceBox: 'RB-123456',
      );

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.idle);
      expect(state.failure, isA<BluetoothFailure>());
      // Nothing was opened, so there is no empty recording to clean up.
      expect(state.recordingId, isNull);
      expect(bluetooth.gpsRequests, isEmpty);
    });

    test('no paired RaceBox falls back to the phone', () async {
      final FakeBluetoothService bluetooth = FakeBluetoothService();
      final ProviderContainer container = containerWith(bluetooth: bluetooth);

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);

      expect(bluetooth.gpsRequests, isEmpty);
      expect(
        container.read(sessionRecorderProvider).phase,
        LapTimerPhase.armed,
      );
    });
  });

  group('getting ready', () {
    (ProviderContainer, FakeBluetoothService, FakeLocationService, List<int>)
    prepared({
      String? raceBox,
      LocationAvailability location = LocationAvailability.grantedAlways,
    }) {
      // How many times the phone's receiver was opened, and closed.
      final List<int> phone = <int>[0, 0];
      final Stream<PositionFix> feed = Stream<PositionFix>.multi((
        MultiStreamController<PositionFix> out,
      ) {
        phone[0]++;
        final StreamSubscription<PositionFix> relay = fixes.stream.listen(
          out.add,
        );
        out.onCancel = () {
          phone[1]++;
          return relay.cancel();
        };
      });
      final FakeBluetoothService bluetooth = FakeBluetoothService();
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore()
        ..setString(pairedObdAdapterKey, 'OBD-1');
      if (raceBox != null) prefs.setString(pairedRaceBoxKey, raceBox);
      final FakeLocationService service = FakeLocationService(
        state: location,
        fixes: feed,
      );
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          recordingStoreProvider.overrideWithValue(store),
          keyValueStoreProvider.overrideWithValue(prefs),
          bluetoothServiceProvider.overrideWithValue(bluetooth),
          locationServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(bluetooth.dispose);
      return (container, bluetooth, service, phone);
    }

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('the session takes over the same connections', () async {
      final (
        ProviderContainer container,
        FakeBluetoothService bluetooth,
        _,
        List<int> phone,
      ) = prepared();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      LapTimerState state() => container.read(sessionRecorderProvider);

      await recorder.prepare(now: origin);
      expect(state().phase, LapTimerPhase.preparing);
      expect(state().gpsLink, GpsLinkState.acquiring);

      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);
      bluetooth.obdController.add(
        ObdSnapshot(values: const <String, double>{'RPM': 900}, at: origin),
      );
      await settle();
      expect(state().gpsLink, GpsLinkState.live);
      expect(state().obdLink, ObdLinkState.live);
      expect(state().recordingId, isNull);

      // A phone standing still sends nothing more, and is still ready.
      await recorder.start(setup, now: origin.add(const Duration(seconds: 10)));
      expect(state().phase, LapTimerPhase.armed);
      expect(state().gpsLink, GpsLinkState.live);
      expect(state().position?.longitude, -0.004);
      expect(state().obdLink, ObdLinkState.live);
      expect(phone, <int>[1, 0]);
      expect(bluetooth.obdRequests, hasLength(1));

      await drive(<PositionFix>[fixAt(lng: -0.003, seconds: 11)]);
      await recorder.stop();
      final List<RecordedSample> samples = await store.samplesFor(
        state().recordingId!,
      );
      expect(samples, hasLength(1));
      expect(samples.single.obd, isNull, reason: 'read before the session');
    });

    test('cancelling lets go of both, and Start works again at once', () async {
      final (
        ProviderContainer container,
        FakeBluetoothService bluetooth,
        _,
        List<int> phone,
      ) = prepared();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.prepare(now: origin);
      recorder.cancelPreparation();
      expect(container.read(sessionRecorderProvider), const LapTimerState());

      await recorder.prepare(now: origin);
      await settle();
      expect(phone, <int>[2, 1]);
      expect(bluetooth.obdRequests, hasLength(2));
      // The first collector closing must not report over the second.
      expect(
        container.read(sessionRecorderProvider).obdLink,
        ObdLinkState.connecting,
      );
    });

    test('choosing the phone reopens GPS and leaves the adapter be', () async {
      final (
        ProviderContainer container,
        FakeBluetoothService bluetooth,
        _,
        List<int> phone,
      ) = prepared(
        raceBox: 'RB-1',
      );
      bluetooth.gpsOpen = () => StreamController<PositionFix>().stream;
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.prepare(now: origin);
      await settle();
      expect(bluetooth.gpsRequests, hasLength(1));
      expect(phone, <int>[0, 0]);

      await container
          .read(gpsSourcePreferenceProvider.notifier)
          .set(GpsSourcePreference.phone);
      await recorder.prepare(now: origin);
      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);

      expect(phone, <int>[1, 0]);
      expect(
        container.read(sessionRecorderProvider).gpsLink,
        GpsLinkState.live,
      );
      expect(bluetooth.obdRequests, hasLength(1));
    });

    test('location allowed while waiting is noticed', () {
      fakeAsync((FakeAsync async) {
        final (
          ProviderContainer container,
          _,
          FakeLocationService location,
          List<int> phone,
        ) = prepared(
          location: LocationAvailability.denied,
        );
        unawaited(
          container.read(sessionRecorderProvider.notifier).prepare(now: origin),
        );
        async.flushMicrotasks();
        expect(phone, <int>[0, 0]);

        location.state = LocationAvailability.grantedWhileInUse;
        async
          ..elapse(SessionRecorder.sourceRetryDelay)
          ..flushMicrotasks();
        expect(phone, <int>[1, 0]);
        container.read(sessionRecorderProvider.notifier).cancelPreparation();
      });
    });
  });

  group('obd', () {
    /// A container whose fake adapter is paired under `OBD-1`, unless
    /// [adapter] says otherwise. Readings are pushed through
    /// [FakeBluetoothService.obdController] once the session is running.
    (ProviderContainer, FakeBluetoothService) withObd({
      AppFailure? failure,
      String? adapter = 'OBD-1',
    }) {
      final FakeBluetoothService bluetooth = FakeBluetoothService()
        ..obdFailure = failure;
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      if (adapter != null) {
        prefs.setString(pairedObdAdapterKey, adapter);
      }
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          recordingStoreProvider.overrideWithValue(store),
          keyValueStoreProvider.overrideWithValue(prefs),
          bluetoothServiceProvider.overrideWithValue(bluetooth),
          locationServiceProvider.overrideWithValue(
            FakeLocationService(fixes: fixes.stream),
          ),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(bluetooth.dispose);
      return (container, bluetooth);
    }

    ObdSnapshot reading(Map<String, double> values, {int second = 0}) =>
        ObdSnapshot(
          values: values,
          at: origin.add(Duration(seconds: second)),
        );

    /// Delivers whatever the OBD stream is holding.
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('a reading is written once, not onto every sample', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);
      bluetooth.obdController.add(
        reading(<String, double>{'Engine RPM': 3200}),
      );
      await settle();

      await drive(<PositionFix>[
        fixAt(lng: -0.004, seconds: 1),
        fixAt(lng: -0.003, seconds: 2),
        fixAt(lng: -0.002, seconds: 3),
      ]);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);

      expect(samples, hasLength(3));
      // Exactly one sample carries it. Repeating the last known values on
      // every sample would say nothing new and make obd_update a constant —
      // and a sparse column is what RaceRender's ` *OBD` suffix interpolates.
      expect(samples.where((RecordedSample s) => s.obdUpdate).length, 1);
      final RecordedSample carried = samples.firstWhere(
        (RecordedSample s) => s.obdUpdate,
      );
      expect(carried.obd, <String, double>{'Engine RPM': 3200});
      expect(
        samples.where((RecordedSample s) => s.obd != null).length,
        1,
        reason: 'every other sample stores nothing at all',
      );
    });

    test('a later reading lands on a later sample', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      bluetooth.obdController.add(
        reading(<String, double>{'Engine RPM': 3200}),
      );
      await settle();
      await drive(<PositionFix>[fixAt(lng: -0.004, seconds: 1)]);

      bluetooth.obdController.add(
        reading(<String, double>{'Engine RPM': 5400}, second: 2),
      );
      await settle();
      await drive(<PositionFix>[fixAt(lng: -0.003, seconds: 2)]);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);

      expect(samples, hasLength(2));
      expect(samples.first.obd, <String, double>{'Engine RPM': 3200});
      expect(samples.last.obd, <String, double>{'Engine RPM': 5400});
      expect(samples.every((RecordedSample s) => s.obdUpdate), isTrue);
    });

    test('samples between readings carry nothing', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);

      bluetooth.obdController.add(
        reading(<String, double>{'Engine RPM': 3200}),
      );
      await settle();
      // A RaceBox produces 25 fixes a second; an adapter answers a few times a
      // second across every channel put together. Most samples fall in the gap.
      await drive(<PositionFix>[
        fixAt(lng: -0.004, seconds: 1),
        fixAt(lng: -0.0039, seconds: 1.04),
        fixAt(lng: -0.0038, seconds: 1.08),
      ]);
      await recorder.stop();

      final String id = container.read(sessionRecorderProvider).recordingId!;
      final List<RecordedSample> samples = await store.samplesFor(id);
      expect(samples.first.obdUpdate, isTrue);
      expect(
        samples.skip(1).every((RecordedSample s) => s.obd == null),
        isTrue,
      );
      expect(samples.skip(1).every((RecordedSample s) => !s.obdUpdate), isTrue);
    });

    test('the link state reaches the timer', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      expect(
        container.read(sessionRecorderProvider).obdLink,
        ObdLinkState.connecting,
      );

      bluetooth.obdController.add(reading(<String, double>{'Engine RPM': 900}));
      await settle();
      expect(
        container.read(sessionRecorderProvider).obdLink,
        ObdLinkState.live,
      );

      // The dongle loses power mid-session.
      await bluetooth.obdController.close();
      await settle();
      expect(
        container.read(sessionRecorderProvider).obdLink,
        ObdLinkState.lost,
      );
    });

    test('a dropped adapter does not stop the session', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);
      bluetooth.obdController.add(reading(<String, double>{'Engine RPM': 900}));
      await settle();
      await bluetooth.obdController.close();
      await settle();

      await drive(passAt(10));

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase, LapTimerPhase.running);
      expect(state.failure, isNull);
    });

    test('an adapter that is not there never touches the session', () async {
      final (ProviderContainer container, FakeBluetoothService _) = withObd(
        failure: const BluetoothFailure(
          BluetoothFailureReason.connectionFailed,
        ),
      );
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(setup, now: origin);
      await settle();
      await drive(passAt(10));

      final LapTimerState state = container.read(sessionRecorderProvider);
      // The dongle was left at home. The driver still gets their laps: this is
      // engine data riding along with a lap timer, never a precondition for it.
      expect(state.phase, LapTimerPhase.running);
      expect(state.failure, isNull);
      expect(state.obdLink, ObdLinkState.lost);

      final List<RecordedSample> samples = await store.samplesFor(
        state.recordingId!,
      );
      expect(samples, isNotEmpty);
      expect(samples.every((RecordedSample s) => s.obd == null), isTrue);
    });

    test('no paired adapter means no scan at all', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd(adapter: null);

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await settle();

      expect(bluetooth.obdRequests, isEmpty);
      expect(container.read(sessionRecorderProvider).obdLink, ObdLinkState.off);
    });

    test('the configured channels are what get polled', () async {
      final (ProviderContainer container, FakeBluetoothService bluetooth) =
          withObd();

      await container
          .read(sessionRecorderProvider.notifier)
          .start(setup, now: origin);
      await settle();

      expect(bluetooth.obdRequests, hasLength(1));
      expect(bluetooth.obdRequests.single.hardwareId, 'OBD-1');
      // Nothing stored, so the defaults are used — pairing an adapter is
      // enough to start logging without a trip to a settings screen.
      expect(bluetooth.obdRequests.single.channels, isNotEmpty);
    });
  });

  group('an untimed session', () {
    const LapTimerSetup freeDrive = LapTimerSetup.untimed(
      sessionType: SessionType.freeDrive,
    );

    test(
      'never leaves the out-lap, however many times it crosses a line',
      () async {
        final ProviderContainer container = containerWith();
        final SessionRecorder recorder = container.read(
          sessionRecorderProvider.notifier,
        );

        await recorder.start(freeDrive, now: origin);
        // The same route that produces three timed laps on a circuit. With no
        // start line there is no detector to offer it to, so none of it counts.
        await drive(passAt(10));
        await drive(passAt(30));
        await drive(passAt(50));
        await recorder.stop();

        final LapTimerState state = container.read(sessionRecorderProvider);
        expect(state.currentLapNumber, 0);
        expect(state.lastLap, isNull);
        expect(state.bestLap, isNull);

        final RecordedSession? recording = await store.recordingById(
          state.recordingId!,
        );
        expect(recording, isNotNull);
        expect(recording!.sessionType, SessionType.freeDrive);
        // Which is what makes the summary and playback screens work unchanged:
        // one open "out lap" holding the whole drive.
        expect(recording.lapCount, 0);

        final List<RecordedSample> samples = await store.samplesFor(
          state.recordingId!,
        );
        expect(samples, isNotEmpty);
        expect(
          samples.every((RecordedSample sample) => sample.lapNumber == 0),
          isTrue,
        );
      },
    );

    test('stays armed rather than reaching the running phase', () async {
      final ProviderContainer container = containerWith();

      await container
          .read(sessionRecorderProvider.notifier)
          .start(freeDrive, now: origin);
      await drive(passAt(10));

      expect(
        container.read(sessionRecorderProvider).phase,
        LapTimerPhase.armed,
      );
    });

    test('runs until stopped, however far it drives', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(freeDrive, now: origin);
      // Well outside `circuit`, and for far longer than `boundsExitGrace`.
      // A circuit session would have ended itself here; a free drive has no
      // bounds to be outside of, because it has no track.
      await drive(<PositionFix>[
        fixAt(lng: 5, lat: 5, seconds: 10),
        fixAt(lng: 5.01, lat: 5, seconds: 200),
        fixAt(lng: 5.02, lat: 5, seconds: 400),
      ]);

      final LapTimerState state = container.read(sessionRecorderProvider);
      expect(state.phase.isRecording, isTrue);
      expect(state.isOutsideBounds, isFalse);
    });

    // Not reachable from the UI — the chooser offers circuit and free drive
    // only — but the wire contract allows it and the recorder must not assume
    // otherwise, since Perseus keeps track and discipline independent.
    test('an untimed session can still name a layout', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );

      await recorder.start(
        const LapTimerSetup.untimed(
          sessionType: SessionType.hillClimb,
          trackConfigId: 'summit-point-club',
        ),
        now: origin,
      );
      await drive(passAt(10));
      await recorder.stop();

      final RecordedSession recording = (await store.recordingById(
        container.read(sessionRecorderProvider).recordingId!,
      ))!;
      // Track and discipline are independent on the wire, and here.
      expect(recording.trackConfigId, 'summit-point-club');
      expect(recording.sessionType, SessionType.hillClimb);
    });
  });

  group('reset', () {
    test('the next drive starts with no trail', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(
        const LapTimerSetup.untimed(sessionType: SessionType.freeDrive),
        now: origin,
      );
      await drive(passAt(10));
      await recorder.stop();
      expect(recorder.route, isNotEmpty);

      recorder.reset();
      await recorder.prepare(now: origin);

      expect(recorder.route, isEmpty);
    });

    test('returns to idle after a finished session', () async {
      final ProviderContainer container = containerWith();
      final SessionRecorder recorder = container.read(
        sessionRecorderProvider.notifier,
      );
      await recorder.start(setup, now: origin);
      await drive(passAt(10));
      await recorder.stop();

      recorder.reset();

      expect(container.read(sessionRecorderProvider), const LapTimerState());
    });
  });
}
