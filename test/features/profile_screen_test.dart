import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/presentation/driven_tracks_screen.dart';
import 'package:orion/features/profile/presentation/profile_editor_screen.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/features/profile/presentation/score_history_screen.dart';
import 'package:orion/features/profile/presentation/where_you_drove_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/session_row.dart';
import 'package:orion/features/tracks/presentation/track_detail_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_empty_state.dart';
import 'package:orion/widgets/rl_notice.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

Map<String, Object?> _userJson() => <String, Object?>{
  'id': 'user-uuid',
  'firebase_auth_id': 'uid-1',
};

Map<String, Object?> _profileJson() => <String, Object?>{
  'id': 'profile-uuid',
  'user_id': 'user-uuid',
  'username': 'apexhunter',
  'first_name': 'Dale',
  'last_name': 'Fisher',
};

const Map<String, Object?> _statsJson = <String, Object?>{
  'distance_m': 160934.4,
  'driving_time_ms': 8040000,
  'lap_count': 64,
  'tracks': <Object?>[
    <String, Object?>{
      'track_id': 'laguna',
      'distance_m': 128747.52,
      'driving_time_ms': 7200000,
      'lap_count': 64,
    },
    <String, Object?>{'distance_m': 32186.88, 'driving_time_ms': 840000},
  ],
};

const StoredTrack _laguna = StoredTrack(
  id: 'laguna',
  name: 'Laguna Seca',
  official: true,
  types: <TrackType>[TrackType.car],
  configs: <StoredTrackConfig>[
    StoredTrackConfig(
      id: 'laguna-full',
      trackId: 'laguna',
      name: 'Full',
      isDefault: true,
      official: true,
    ),
  ],
);

StoredSession _session(String id, int month, double score, double speed) =>
    StoredSession(
      id: id,
      userId: 'user-uuid',
      trackConfigId: 'laguna-full',
      trackName: 'Laguna Seca',
      configName: 'Full',
      startedAt: DateTime.utc(2026, month, 14, 18),
      summary: StoredSessionSummary(
        scoreOverall: score,
        topSpeedMph: speed,
        bestLapMs: 101338,
      ),
    );

final List<StoredSession> _sessions = <StoredSession>[
  _session('best', 9, 9.1, 121),
  _session('fastest', 3, 6.9, 134),
];

ScriptedHttpService _http({Object? profile, Object? stats = _statsJson}) =>
    ScriptedHttpService(
      <Object?>[],
      routes: <String, Object?>{
        ApiEndpoints.currentUser: _userJson(),
        ApiEndpoints.profileOf('user-uuid'): profile ?? _profileJson(),
        ApiEndpoints.myStats: stats,
      },
    );

Widget _host(
  ScriptedHttpService http, {
  List<StoredSession> sessions = const <StoredSession>[],
}) {
  return ProviderScope(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(
        FakeAuthService(initialUser: _user),
      ),
      httpServiceProvider.overrideWithValue(http),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(sessions)),
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(const <StoredTrack>[_laguna]),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      onGenerateRoute: (RouteSettings _) => ProfileScreen.route(),
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .byWidgetPredicate(
            (Widget w) => w is Scrollable && w.axis == Axis.vertical,
          )
          .last,
    );

/// Taps [target] and lets the new screen slide in. By time rather than by
/// settling: the screens behind these taps load their own data.
Future<void> _open(WidgetTester tester, Finder target) async {
  await _scrollTo(tester, target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('a 404 offers to create a profile instead of showing an error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_http(profile: const NotFoundFailure())));
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(find.text('Set up your profile'), findsOneWidget);
    // Nothing to edit, so no second button competing with the empty state.
    expect(find.text('Edit'), findsNothing);

    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditorScreen), findsOneWidget);
  });

  testWidgets('a real failure shows a retry rather than an empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(_http(profile: const ServerFailure(statusCode: 500))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set up your profile'), findsNothing);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Please try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('retry asks again for a user id that failed to load', (
    WidgetTester tester,
  ) async {
    final ScriptedHttpService http = _http();
    http.routes[ApiEndpoints.currentUser] = const NetworkFailure();
    await tester.pumpWidget(_host(http));
    await tester.pumpAndSettle();

    http.routes[ApiEndpoints.currentUser] = _userJson();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Dale Fisher'), findsOneWidget);
  });

  testWidgets('shows who the driver is, and Edit opens the editor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();

    expect(find.byType(RlAvatar), findsOneWidget);
    expect(find.text('Dale Fisher'), findsOneWidget);
    expect(find.text('@apexhunter'), findsOneWidget);
    expect(find.text('2 sessions since March 2026'), findsOneWidget);
    expect(find.text('driver@example.com'), findsNothing);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditorScreen), findsOneWidget);
  });

  testWidgets('shows the figures', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();

    expect(find.text('91'), findsOneWidget);
    expect(find.text('14 Sep 2026'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('2h 14m'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('134 mph'), findsOneWidget);
    await _scrollTo(tester, find.text('See all'));
    expect(find.text('1 track, 1 layout'), findsOneWidget);
  });

  testWidgets('the best score opens its session', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();
    await _open(tester, find.text('91'));

    expect(
      tester
          .widget<SessionSummaryScreen>(find.byType(SessionSummaryScreen))
          .sessionId,
      'best',
    );
  });

  testWidgets('the top speed opens its session', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();
    await _open(tester, find.text('134 mph'));

    expect(
      tester
          .widget<SessionSummaryScreen>(find.byType(SessionSummaryScreen))
          .sessionId,
      'fastest',
    );
  });

  testWidgets('the average opens every scored session, highest first', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();
    await _open(tester, find.text('Average score'));

    expect(find.byType(ScoreHistoryScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel('Scores of 2 sessions, average 80, highest 91'),
      findsOneWidget,
    );
    await _scrollTo(tester, find.byType(SessionRow).last);
    expect(find.byType(SessionRow), findsNWidgets(2));
  });

  testWidgets('each total opens its own split by track', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();
    await _open(tester, find.text('Laps'));

    expect(find.byType(WhereYouDroveScreen), findsOneWidget);
    expect(find.text('64'), findsNWidgets(2));
    // No laps were timed on the free drives, so they are not a row here.
    expect(find.text('Free drives'), findsNothing);

    await tester.tap(find.text('Distance'));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('Free drives'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
  });

  testWidgets('totals without a split open nothing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _http(stats: <String, Object?>{..._statsJson}..remove('tracks')),
        sessions: _sessions,
      ),
    );
    await tester.pumpAndSettle();
    await _open(tester, find.text('Laps'));

    expect(find.byType(WhereYouDroveScreen), findsNothing);
  });

  testWidgets('See all lists the tracks, and a track opens its page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_http(), sessions: _sessions));
    await tester.pumpAndSettle();
    await _open(tester, find.text('See all'));

    expect(find.byType(DrivenTracksScreen), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('1:41.338'), findsOneWidget);

    await _open(tester, find.text('Laguna Seca'));
    expect(find.byType(TrackDetailScreen), findsOneWidget);
  });

  testWidgets('a new driver sees zeros and how to get a score', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(_http(stats: const <String, Object?>{'tracks': <Object?>[]})),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Finish a session with timed laps to get your first score.'),
      findsOneWidget,
    );
    expect(find.text('0m'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('See all'), findsNothing);
  });

  testWidgets('totals that fail leave the rest of the profile standing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(_http(stats: const NotFoundFailure()), sessions: _sessions),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RlNotice), findsOneWidget);
    expect(find.text('91'), findsOneWidget);
    await _scrollTo(tester, find.text('See all'));
    expect(find.text('1 track, 1 layout'), findsOneWidget);
  });
}
