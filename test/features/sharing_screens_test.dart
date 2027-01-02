import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/features/sessions/presentation/driver_score_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/settings/presentation/privacy_settings_screen.dart';
import 'package:orion/features/sharing/application/driver_lists.dart';
import 'package:orion/features/sharing/application/shared_session.dart';
import 'package:orion/features/sharing/presentation/driver_list_screen.dart';
import 'package:orion/features/sharing/presentation/driver_profile_screen.dart';
import 'package:orion/features/sharing/presentation/find_drivers_screen.dart';
import 'package:orion/features/sharing/presentation/session_access_screen.dart';
import 'package:orion/features/sharing/presentation/shared_feed_screen.dart';
import 'package:orion/features/sharing/presentation/shared_session_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_driver.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';
import '../support/sharing_fixtures.dart';

void main() {
  late Map<String, Object?> routes;
  late ScriptedHttpService http;

  Map<String, Object?> profile({String visibility = 'private'}) =>
      <String, Object?>{
        'id': 'profile-uuid',
        'user_id': 'user-uuid',
        'username': 'apexhunter',
        'first_name': 'Dale',
        'last_name': 'Fisher',
        'visibility': visibility,
      };

  setUp(() {
    routes = <String, Object?>{
      '/me/social': socialJson(followers: 4, following: 2),
      '/me/stats': const <String, Object?>{},
      '/users/me': const <String, Object?>{
        'id': 'user-uuid',
        'firebase_auth_id': 'uid-1',
      },
      '/profiles/user-uuid': profile(),
    };
    http = ScriptedHttpService(<Object?>[], routes: routes);
  });

  Future<void> show(WidgetTester tester, Widget home) async {
    tester.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authServiceProvider.overrideWithValue(
            FakeAuthService(
              initialUser: const AuthUser(
                id: 'uid-1',
                email: 'driver@example.com',
                isEmailVerified: true,
              ),
            ),
          ),
          httpServiceProvider.overrideWithValue(http),
          sessionStoreProvider.overrideWithValue(
            FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]),
          ),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          roadMapTileSourceProvider.overrideWith(
            (Ref ref, Brightness brightness) => FakeMapTileSource(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Iterable<String> asked(String method) => <String>[
    for (int i = 0; i < http.paths.length; i++)
      if (http.writes[i].method == method)
        http.paths[i].replaceFirst('/api/v1', ''),
  ];

  group('looking a driver up', () {
    testWidgets('says how, finds them, and asks to follow', (
      WidgetTester tester,
    ) async {
      routes['/drivers'] = <String, Object?>{
        'drivers': <Object?>[lockedDriverJson()],
      };
      await show(tester, const FindDriversScreen());
      expect(find.text('Look up a driver'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), '@alex_r');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Alex R.'), findsOneWidget);
      expect(find.text('@alex_r'), findsWidgets);

      routes['/drivers/driver-1/follow'] = lockedDriverJson(
        following: 'requested',
      );
      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/drivers/driver-1/follow']);
      expect(find.text('Requested'), findsOneWidget);
    });

    testWidgets('says why a private driver might be missing', (
      WidgetTester tester,
    ) async {
      routes['/drivers'] = const <String, Object?>{'drivers': <Object?>[]};
      await show(tester, const FindDriversScreen());
      await tester.enterText(find.byType(EditableText), 'nobody');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('No driver found'), findsOneWidget);
      expect(find.textContaining('the whole username'), findsOneWidget);
    });

    testWidgets('needs a username of their own first', (
      WidgetTester tester,
    ) async {
      routes['/profiles/user-uuid'] = const NotFoundFailure();
      await show(tester, const FindDriversScreen());
      expect(find.text('Set up your profile first'), findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
    });
  });

  group('follow requests', () {
    setUp(() {
      routes['/me/social'] = socialJson(requests: 1);
      routes['/me/follow-requests'] = driverPageJson(<Map<String, Object?>>[
        lockedDriverJson(followsYou: 'requested'),
      ]);
    });

    testWidgets('are answered from the profile', (WidgetTester tester) async {
      routes['/me/follow-requests/driver-1'] = lockedDriverJson(
        followsYou: 'following',
      );
      await show(tester, const ProfileScreen());
      expect(find.text('1 follow request'), findsOneWidget);
      await tester.tap(find.text('1 follow request'));
      await tester.pumpAndSettle();
      expect(find.text('Alex R.'), findsOneWidget);

      routes['/me/social'] = socialJson(followers: 1);
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/me/follow-requests/driver-1']);
      expect(find.text('No requests waiting'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.textContaining('follow request'), findsNothing);
      expect(find.text('follower'), findsOneWidget);
    });

    testWidgets('can be declined', (WidgetTester tester) async {
      routes['/me/follow-requests/driver-1'] = null;
      await show(tester, const DriverListScreen(kind: DriverListKind.requests));
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();
      expect(asked('DELETE'), <String>['/me/follow-requests/driver-1']);
      expect(find.text('No requests waiting'), findsOneWidget);
    });

    testWidgets('one that fails stays, and says so', (
      WidgetTester tester,
    ) async {
      routes['/me/follow-requests/driver-1'] = const NetworkFailure();
      await show(tester, const DriverListScreen(kind: DriverListKind.requests));
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(find.text('Alex R.'), findsOneWidget);
      expect(find.textContaining('No connection'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
    });
  });

  testWidgets('a follower is only removed once confirmed', (
    WidgetTester tester,
  ) async {
    routes['/me/followers'] = driverPageJson(<Map<String, Object?>>[
      driverJson(followsYou: 'following'),
    ]);
    routes['/me/followers/driver-1'] = null;
    await show(tester, const DriverListScreen(kind: DriverListKind.followers));
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Alex Rivera?'), findsOneWidget);
    expect(asked('DELETE'), isEmpty);
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(asked('DELETE'), <String>['/me/followers/driver-1']);
    expect(find.text('No followers yet'), findsOneWidget);
  });

  group("another driver's page", () {
    ApiDriver card(Map<String, Object?> json) => ApiDriver.fromJson(json);

    testWidgets('a private one shows who they are and nothing else', (
      WidgetTester tester,
    ) async {
      routes['/drivers/driver-1'] = driverProfileJson(lockedDriverJson());
      await show(tester, DriverProfileScreen(driver: card(lockedDriverJson())));
      expect(find.text('Alex R.'), findsOneWidget);
      expect(find.text('This profile is private'), findsOneWidget);
      expect(find.text('followers'), findsNothing);
      expect(http.paths.where((String p) => p.endsWith('/sessions')), isEmpty);
    });

    testWidgets('one that closes while open takes its sessions with it', (
      WidgetTester tester,
    ) async {
      routes['/drivers/driver-1'] = driverProfileJson(driverJson());
      routes['/drivers/driver-1/sessions'] = sharedPageJson(
        <Map<String, Object?>>[sharedSessionJson()],
      );
      await show(tester, DriverProfileScreen(driver: card(driverJson())));
      expect(find.text('Hillside Raceway'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      routes['/drivers/driver-1'] = driverProfileJson(lockedDriverJson());
      routes['/drivers/driver-1/sessions'] = const NotFoundFailure();
      await _comeBack(tester);
      expect(find.text('Hillside Raceway'), findsNothing);
      expect(find.text('This profile is private'), findsOneWidget);
    });

    testWidgets('an account deleted while open says so', (
      WidgetTester tester,
    ) async {
      routes['/drivers/driver-1'] = driverProfileJson(driverJson());
      routes['/drivers/driver-1/sessions'] = sharedPageJson(
        <Map<String, Object?>>[sharedSessionJson()],
      );
      await show(tester, DriverProfileScreen(driver: card(driverJson())));
      routes['/drivers/driver-1'] = const NotFoundFailure();
      routes['/drivers/driver-1/sessions'] = const NotFoundFailure();
      await _comeBack(tester);
      expect(find.text("This driver isn't available"), findsOneWidget);
      expect(find.text('Hillside Raceway'), findsNothing);
      expect(find.text('Follow'), findsNothing);
    });

    testWidgets('blocking asks first, then leaves', (
      WidgetTester tester,
    ) async {
      routes['/drivers'] = <String, Object?>{
        'drivers': <Object?>[lockedDriverJson()],
      };
      routes['/drivers/driver-1'] = driverProfileJson(lockedDriverJson());
      routes['/drivers/driver-1/block'] = null;
      await show(tester, const FindDriversScreen());
      await tester.enterText(find.byType(EditableText), 'alex_r');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alex R.'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), isEmpty);
      routes['/drivers'] = const <String, Object?>{'drivers': <Object?>[]};
      await tester.tap(find.text('Block').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/drivers/driver-1/block']);
      expect(find.byType(DriverProfileScreen), findsNothing);
      // The search is out of date the moment they are blocked.
      expect(find.text('Alex R.'), findsNothing);
    });
  });

  group("another driver's session", () {
    void serve({bool byName = false}) {
      final Map<String, Object?> json = sharedSessionJson(
        sharedWithYou: byName,
      );
      routes
        ..['/shared/sessions'] = sharedPageJson(<Map<String, Object?>>[json])
        ..['/shared/sessions/$sessionId'] = sharedSingleJson(json)
        ..['/shared/sessions/$sessionId/summary'] = <String, Object?>{
          ...summaryJson(),
          'computed_at': '2026-07-20T15:00:00.000Z',
        }
        ..['/opportunities'] = emptyOpportunitiesJson()
        ..['/corners'] = sessionCornersJson()
        ..['/segments'] = segmentsJson()
        ..['/laps'] = <String, Object?>{'laps': <Object?>[]}
        ..['/samples'] = <String, Object?>{'samples': <Object?>[]}
        ..['/analysis/gg'] = ggJson();
    }

    Future<void> open(WidgetTester tester) async {
      await show(tester, const SharedFeedScreen());
      expect(find.text('Alex Rivera'), findsOneWidget);
      await tester.tap(find.text('Hillside Raceway'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionSummaryScreen), findsOneWidget);
    }

    testWidgets('says whose it is, and offers nothing that changes it', (
      WidgetTester tester,
    ) async {
      serve();
      await open(tester);
      expect(find.text('Alex Rivera'), findsOneWidget);
      expect(find.text('1:28.41'), findsOneWidget);
      // The menu is where delete, export and sharing live.
      expect(find.bySemanticsLabel('More options'), findsNothing);
      // Every read goes through the routes that check who is asking.
      expect(
        http.paths.where((String p) => p.startsWith('/api/v1/sessions')),
        isEmpty,
      );
    });

    testWidgets('one shared by name can be taken off the list', (
      WidgetTester tester,
    ) async {
      serve(byName: true);
      await open(tester);
      await tester.tap(find.bySemanticsLabel('More options'));
      await tester.pumpAndSettle();
      for (final String own in <String>['Delete session', 'Export data']) {
        expect(find.text(own), findsNothing);
      }
      routes['/shared/sessions'] = sharedPageJson(<Map<String, Object?>>[]);
      await tester.tap(find.text('Remove from my list'));
      await tester.pumpAndSettle();
      expect(asked('DELETE'), <String>['/shared/sessions/$sessionId']);
      expect(find.byType(SharedSessionScreen), findsNothing);
      expect(find.text('Nothing shared yet'), findsOneWidget);
    });

    testWidgets('taken back while a chart is open closes it and says so', (
      WidgetTester tester,
    ) async {
      serve();
      await open(tester);
      await tester.tap(find.text('Pace'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverScoreScreen), findsOneWidget);

      routes
        ..['/shared/sessions'] = sharedPageJson(<Map<String, Object?>>[])
        ..['/shared/sessions/$sessionId'] = const NotFoundFailure();
      await tester.pump(SharedSessionController.interval);
      await tester.pumpAndSettle();

      expect(find.byType(DriverScoreScreen), findsNothing);
      expect(find.text("This session isn't available"), findsOneWidget);
      expect(find.text('1:28.41'), findsNothing);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing shared yet'), findsOneWidget);
    });

    testWidgets('losing signal leaves it up', (WidgetTester tester) async {
      serve();
      await open(tester);
      routes['/shared/sessions/$sessionId'] = const NetworkFailure();
      await tester.pump(SharedSessionController.interval);
      await tester.pumpAndSettle();
      expect(find.text('1:28.41'), findsOneWidget);
    });

    testWidgets('a renamed driver shows under the new name', (
      WidgetTester tester,
    ) async {
      serve();
      await open(tester);
      routes['/shared/sessions/$sessionId'] = sharedSingleJson(
        sharedSessionJson(driver: driverJson(name: 'Alex Moreno')),
      );
      await tester.pump(SharedSessionController.interval);
      await tester.pumpAndSettle();
      expect(find.text('Alex Moreno'), findsOneWidget);
    });
  });

  group('who can see one of my sessions', () {
    setUp(() {
      routes['/sessions/$sessionId/shares'] = const <String, Object?>{
        'drivers': <Object?>[],
      };
      routes['/me/following'] = driverPageJson(<Map<String, Object?>>[
        driverJson(following: 'following'),
      ]);
    });

    testWidgets('can be kept to myself', (WidgetTester tester) async {
      routes['/sessions/$sessionId/visibility'] = <String, Object?>{
        ...sessionJson(),
        'visibility': 'private',
      };
      await show(tester, SessionAccessScreen(sessionId: sessionId));
      expect(find.text('Your followers'), findsOneWidget);
      await tester.tap(find.text('Only you'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/sessions/$sessionId/visibility']);
    });

    testWidgets('names everyone on a public profile', (
      WidgetTester tester,
    ) async {
      routes['/profiles/user-uuid'] = profile(visibility: 'public');
      await show(tester, SessionAccessScreen(sessionId: sessionId));
      expect(find.text('Anyone on Orion'), findsOneWidget);
      expect(find.text('Your followers'), findsNothing);
    });

    testWidgets('can be shared with one driver, and taken back', (
      WidgetTester tester,
    ) async {
      final String share = '/sessions/$sessionId/shares/driver-1';
      await show(tester, SessionAccessScreen(sessionId: sessionId));
      await tester.tap(find.text('Share with a driver'));
      await tester.pumpAndSettle();

      routes[share] = <String, Object?>{
        'drivers': <Object?>[driverJson()],
      };
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>[share]);
      expect(find.text('Shared'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      routes[share] = const <String, Object?>{'drivers': <Object?>[]};
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(asked('DELETE'), <String>[share]);
      expect(find.text('Alex Rivera'), findsNothing);
    });
  });

  group('who can see my profile', () {
    testWidgets('going public is confirmed first', (WidgetTester tester) async {
      await show(tester, const PrivacySettingsScreen());
      await tester.tap(find.text('Anyone on Orion'));
      await tester.pumpAndSettle();
      expect(find.text('Make your profile public?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), isEmpty);

      await tester.tap(find.text('Anyone on Orion'));
      await tester.pumpAndSettle();
      routes['/profile'] = profile(visibility: 'public');
      await tester.tap(find.text('Make it public'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/profile']);
      final Object? body = http.writes
          .lastWhere((({String method, Object? body}) w) => w.method == 'PUT')
          .body;
      // Nothing else about the profile goes with it.
      expect(body, <String, Object?>{'visibility': 'public'});
    });

    testWidgets('going private is one tap', (WidgetTester tester) async {
      routes['/profiles/user-uuid'] = profile(visibility: 'public');
      await show(tester, const PrivacySettingsScreen());
      routes['/profile'] = profile();
      await tester.tap(find.text('Only followers you accept'));
      await tester.pumpAndSettle();
      expect(asked('PUT'), <String>['/profile']);
    });
  });
}

/// Leaves the app and returns to it.
Future<void> _comeBack(WidgetTester tester) async {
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
}
