import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_bounds.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/recording_upload_controller.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/lap_timer/presentation/session_saved_screen.dart';
import 'package:orion/features/lap_timer/presentation/widgets/road_map.dart';
import 'package:orion/features/shell/application/upload_scheduler.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/api/models/track_geometry.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_activity_dots.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_map.dart';
import 'package:orion/widgets/rl_progress_bar.dart';

import '../support/fake_map_tile_source.dart';
import '../support/fake_recording_store.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';

const String _id = 'rec-1';

const LapTimerSetup _circuit = LapTimerSetup(
  trackConfigId: 'full',
  startLine: GeoSegment(
    a: GeoPoint(latitude: -0.002, longitude: 0),
    b: GeoPoint(latitude: 0.002, longitude: 0),
  ),
);

const StoredTrack _track = StoredTrack(
  id: 'ridgeline',
  name: 'Ridgeline Raceway',
  official: true,
  types: <TrackType>[],
  configs: <StoredTrackConfig>[
    StoredTrackConfig(
      id: 'full',
      trackId: 'ridgeline',
      name: 'Full Course',
      isDefault: true,
      official: true,
    ),
  ],
);

/// An upload attempt the test finishes by hand.
class _HeldScheduler extends UploadScheduler {
  _HeldScheduler(this.attempt);

  final Future<void> attempt;

  @override
  void build() {}

  @override
  Future<void> uploadNow() => attempt;
}

/// Long enough for a rebuild. The dots never settle while an upload runs.
Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FakeRecordingStore recordings;
  late Completer<void> attempt;

  setUp(() {
    recordings = FakeRecordingStore();
  });

  Future<void> pump(
    WidgetTester tester, {
    LapTimerSetup setup = _circuit,
    LapTime? bestLap = const LapTime.fromMilliseconds(101470),
    SessionEnd end = SessionEnd.driver,
    List<GeoPoint> driven = const <GeoPoint>[],
    List<StoredSession> synced = const <StoredSession>[],
  }) async {
    // Made here rather than in setUp, so it completes in the test's own zone.
    attempt = Completer<void>();
    final DateTime start = DateTime.utc(2026, 9, 12, 9);
    await recordings.startRecording(
      id: _id,
      trackConfigId: setup.trackConfigId,
      sessionType: setup.sessionType,
      startedAt: start,
    );
    await recordings.finishRecording(
      _id,
      start.add(const Duration(minutes: 23, seconds: 58)),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          recordingStoreProvider.overrideWithValue(recordings),
          sessionStoreProvider.overrideWithValue(FakeSessionStore(synced)),
          trackStoreProvider.overrideWithValue(
            FakeTrackStore(const <StoredTrack>[_track]),
          ),
          roadMapTileSourceProvider.overrideWith(
            (Ref ref, Brightness brightness) => FakeMapTileSource(),
          ),
          uploadSchedulerProvider.overrideWith(
            () => _HeldScheduler(attempt.future),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: SessionSavedScreen(
            recordingId: _id,
            setup: setup,
            bestLap: bestLap,
            lapCount: 14,
            end: end,
            driven: driven,
          ),
        ),
      ),
    );
    await settle(tester);
  }

  void sent(WidgetTester tester, int percent) =>
      ProviderScope.containerOf(
        tester.element(find.byType(SessionSavedScreen)),
      ).read(uploadProgressProvider.notifier).state = (
        recordingId: _id,
        percent: percent,
      );

  bool canViewSummary(WidgetTester tester) =>
      tester
          .widget<RlButton>(find.widgetWithText(RlButton, 'View summary'))
          .onPressed !=
      null;

  testWidgets('shows the session, and uploading while the attempt runs', (
    WidgetTester tester,
  ) async {
    await pump(tester);

    expect(find.text('Ridgeline Raceway · Full Course'), findsOneWidget);
    expect(find.text('Session saved'), findsOneWidget);
    expect(find.text('1:41.470'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('23:58'), findsOneWidget);
    expect(find.text('Uploading…'), findsOneWidget);
    expect(find.text('Ended when you left the track.'), findsNothing);
    expect(canViewSummary(tester), isFalse);
  });

  testWidgets('shows how much is sent, then that the server is storing it', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(find.textContaining('You can leave this screen.'), findsOneWidget);

    sent(tester, 45);
    await settle(tester);
    expect(find.text('Uploading 45%'), findsOneWidget);
    expect(find.byType(RlProgressBar), findsOneWidget);
    expect(find.byType(RlActivityDots), findsNothing);

    sent(tester, 100);
    await settle(tester);
    expect(find.text('Finishing upload…'), findsOneWidget);
    expect(find.byType(RlProgressBar), findsNothing);
    expect(find.byType(RlActivityDots), findsOneWidget);
  });

  testWidgets('says what an uploaded session is still waiting for', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await recordings.setUploadState(
      _id,
      RecordingUploadState.uploaded,
      remoteSessionId: 'server-1',
    );
    await settle(tester);
    expect(find.text('Loading your summary…'), findsOneWidget);

    attempt.complete();
    await settle(tester);
    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(RlActivityDots), findsNothing);
  });

  testWidgets('says it is waiting once the attempt gave up', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    attempt.complete();
    await settle(tester);

    expect(find.text('Not uploaded yet'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(canViewSummary(tester), isFalse);
  });

  testWidgets('stays uploaded, with the summary open, once the copy is gone', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      synced: const <StoredSession>[
        StoredSession(id: 'server-1', userId: 'user-1'),
      ],
    );
    await recordings.setUploadState(
      _id,
      RecordingUploadState.uploaded,
      remoteSessionId: 'server-1',
    );
    await settle(tester);
    await recordings.deleteRecording(_id);
    await settle(tester);

    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('23:58'), findsOneWidget);
    expect(canViewSummary(tester), isTrue);
  });

  testWidgets('opens the summary of an upload that finished while locked', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      synced: const <StoredSession>[
        StoredSession(id: 'server-1', userId: 'user-1'),
      ],
    );
    // Uploaded, synced and deleted with no frame drawn in between.
    await recordings.setUploadState(
      _id,
      RecordingUploadState.uploaded,
      remoteSessionId: 'server-1',
    );
    await tester.idle();
    await recordings.deleteRecording(_id);
    await tester.idle();
    attempt.complete();
    await settle(tester);

    expect(find.text('Uploaded'), findsOneWidget);
    expect(canViewSummary(tester), isTrue);
  });

  testWidgets('keeps the summary shut until the session has synced', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await recordings.setUploadState(
      _id,
      RecordingUploadState.uploaded,
      remoteSessionId: 'server-1',
    );
    await settle(tester);

    expect(find.text('Uploaded'), findsOneWidget);
    expect(canViewSummary(tester), isFalse);
  });

  testWidgets('says so when the server refused it', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await recordings.setUploadState(_id, RecordingUploadState.failed);
    await settle(tester);

    expect(find.text('Not uploaded yet'), findsOneWidget);
  });

  testWidgets('says why a session ended by itself', (
    WidgetTester tester,
  ) async {
    await pump(tester, end: SessionEnd.leftTrack);

    expect(find.text('Ended when you left the track.'), findsOneWidget);
  });

  testWidgets('a free drive shows all of itself on the map', (
    WidgetTester tester,
  ) async {
    // Seven miles or so, further than the map shows while driving.
    const List<GeoPoint> driven = <GeoPoint>[
      GeoPoint(latitude: 33.70, longitude: -117.80),
      GeoPoint(latitude: 33.76, longitude: -117.88),
      GeoPoint(latitude: 33.78, longitude: -117.84),
    ];
    await pump(
      tester,
      setup: const LapTimerSetup.untimed(sessionType: SessionType.freeDrive),
      bestLap: null,
      driven: driven,
    );

    final RlMap map = tester.widget<RlMap>(find.byType(RlMap));
    final GeoBounds framed = map.bounds.padded(const Distance.fromMetres(100));
    expect(driven.every(framed.contains), isTrue);
    expect(map.interactive, isFalse);
  });

  testWidgets('Done is the only way out', (WidgetTester tester) async {
    await pump(tester);
    expect(find.text('Done'), findsOneWidget);
    expect(find.bySemanticsLabel('Close'), findsNothing);
  });

  testWidgets('a free drive has no laps to report', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      setup: const LapTimerSetup.untimed(sessionType: SessionType.freeDrive),
      bestLap: null,
    );

    expect(find.byType(RoadMap), findsNothing);
    expect(find.text('Free drive'), findsOneWidget);
    expect(find.text('Laps'), findsNothing);
    expect(find.text('best lap'), findsNothing);
    expect(find.text('23:58'), findsOneWidget);
  });
}
