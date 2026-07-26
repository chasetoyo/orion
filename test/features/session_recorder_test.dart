import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/core/units/geo_bounds.dart';
import 'package:raceline/core/units/geo_point.dart';
import 'package:raceline/core/units/position_fix.dart';
import 'package:raceline/features/lap_timer/application/lap_timer_state.dart';
import 'package:raceline/features/lap_timer/application/session_recorder.dart';
import 'package:raceline/services/api/models/track_geometry.dart';
import 'package:raceline/services/database/database_providers.dart';
import 'package:raceline/services/database/drift/app_database.dart';
import 'package:raceline/services/database/drift/drift_recording_store.dart';
import 'package:raceline/services/database/recorded_session.dart';
import 'package:raceline/services/database/recording_store.dart';
import 'package:raceline/services/location/location_providers.dart';
import 'package:raceline/services/location/location_service.dart';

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
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        recordingStoreProvider.overrideWithValue(store),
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

  group('reset', () {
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
