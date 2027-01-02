import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/features/sharing/application/driver_lists.dart';
import 'package:orion/features/sharing/application/driver_search.dart';
import 'package:orion/features/sharing/application/drivers.dart';
import 'package:orion/features/sharing/application/paged_list.dart';
import 'package:orion/features/sharing/application/session_access.dart';
import 'package:orion/features/sharing/application/shared_session.dart';
import 'package:orion/features/sharing/application/shared_session_lists.dart';
import 'package:orion/features/sharing/application/social_counts.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/models/api_driver.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/shared_session_id.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/database/drift/drift_session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';
import '../support/sharing_fixtures.dart';

final String _sharedId = SharedSessionId.of(sessionId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, Object?> routes;
  late ScriptedHttpService http;
  late FakeSessionStore store;
  late ProviderContainer container;

  setUp(() {
    routes = <String, Object?>{'/me/social': socialJson()};
    http = ScriptedHttpService(<Object?>[], routes: routes);
    store = FakeSessionStore();
    container = ProviderContainer(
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
        sessionStoreProvider.overrideWithValue(store),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);
  });

  void keep(ProviderListenable<Object?> provider) =>
      container.listen(provider, (_, _) {}, onError: (_, _) {});

  group('what the server says about a driver', () {
    test('reads as private and closed when it says nothing', () {
      final ApiDriver driver = ApiDriver.fromJson(const <String, Object?>{
        'id': 'd',
        'username': 'sam',
      });
      expect(driver.isPrivate, isTrue);
      expect(driver.canView, isFalse);
      expect(driver.displayName, 'sam');
      expect(driver.following, FollowState.none);
    });

    test('an unknown visibility is the closed one', () {
      expect(ProfileVisibility.fromApi('friends'), ProfileVisibility.private);
      expect(ProfileVisibility.fromApi(null), ProfileVisibility.private);
      expect(ProfileVisibility.fromApi('public'), ProfileVisibility.public);
    });
  });

  group('the routes', () {
    test("another driver's session is only ever read from the shared ones", () {
      const String shared = '/api/v1/shared/sessions/$sessionId';
      for (final String path in <String>[
        ApiEndpoints.sessionLaps(_sharedId),
        ApiEndpoints.sessionSamples(_sharedId),
        ApiEndpoints.sessionSummary(_sharedId),
      ]) {
        expect(path, startsWith('$shared/'));
      }
      expect(
        ApiEndpoints.sessionLaps(sessionId),
        '/api/v1/sessions/$sessionId/laps',
      );
    });
  });

  group('search', () {
    test('is not asked for under three letters', () async {
      keep(driverSearchProvider('al'));
      expect(await container.read(driverSearchProvider('al').future), isNull);
      expect(http.paths, isEmpty);
    });

    test('drops spaces and the @', () {
      expect(searchedUsername('  @alex_r '), 'alex_r');
      expect(searchedUsername('alex'), 'alex');
    });

    test('sends the username and keeps who it found', () async {
      routes['/drivers'] = <String, Object?>{
        'drivers': <Object?>[driverJson()],
      };
      keep(driverSearchProvider('alex'));
      final List<ApiDriver>? found = await container.read(
        driverSearchProvider('alex').future,
      );
      expect(found!.single.username, 'alex_r');
      expect(http.queries.single, <String, Object?>{'username': 'alex'});
      expect(container.read(driversProvider).keys, <String>['driver-1']);
    });
  });

  group('following', () {
    test('a private driver is asked, and every screen hears of it', () async {
      routes['/drivers/driver-1/follow'] = lockedDriverJson(
        following: 'requested',
      );
      keep(driverActionsProvider('driver-1'));
      final bool done = await container
          .read(driverActionsProvider('driver-1').notifier)
          .follow();
      expect(done, isTrue);
      expect(http.writes.single.method, 'PUT');
      expect(
        container.read(driversProvider)['driver-1']!.following,
        FollowState.requested,
      );
    });

    test('a failure is kept for the row to show', () async {
      routes['/drivers/driver-1/follow'] = const NetworkFailure();
      keep(driverActionsProvider('driver-1'));
      final bool done = await container
          .read(driverActionsProvider('driver-1').notifier)
          .follow();
      expect(done, isFalse);
      final DriverActionState state = container.read(
        driverActionsProvider('driver-1'),
      );
      expect(state.failure, isA<ConnectionFailure>());
      expect(state.isBusy, isFalse);
    });

    test('accepting takes the request off the list and the count', () async {
      routes['/me/social'] = socialJson(requests: 2);
      routes['/me/follow-requests'] = driverPageJson(<Map<String, Object?>>[
        lockedDriverJson(followsYou: 'requested'),
        driverJson(id: 'driver-2', username: 'sam'),
      ]);
      routes['/me/follow-requests/driver-1'] = lockedDriverJson(
        followsYou: 'following',
      );
      const DriverListKind kind = DriverListKind.requests;
      keep(driverListProvider(kind));
      keep(waitingRequestsProvider);
      await container.read(driverListProvider(kind).future);
      await container.read(socialCountsProvider.future);
      expect(container.read(waitingRequestsProvider), 2);

      routes['/me/social'] = socialJson(followers: 1, requests: 1);
      await container.read(driverActionsProvider('driver-1').notifier).accept();

      final PagedList<ApiDriver> left = container
          .read(driverListProvider(kind))
          .requireValue;
      expect(left.items.single.id, 'driver-2');
      expect(left.total, 1);
      await container.read(socialCountsProvider.future);
      expect(container.read(waitingRequestsProvider), 1);
    });
  });

  group('a long list', () {
    test('reads on from where it is, and never repeats a driver', () async {
      const DriverListKind kind = DriverListKind.followers;
      routes['/me/followers'] = driverPageJson(<Map<String, Object?>>[
        driverJson(id: 'a'),
        driverJson(id: 'b'),
      ], total: 3);
      keep(driverListProvider(kind));
      await container.read(driverListProvider(kind).future);

      routes['/me/followers'] = driverPageJson(<Map<String, Object?>>[
        driverJson(id: 'b'),
        driverJson(id: 'c'),
      ], total: 3);
      await container.read(driverListProvider(kind).notifier).loadMore();

      final PagedList<ApiDriver> list = container
          .read(driverListProvider(kind))
          .requireValue;
      expect(list.items.map((ApiDriver d) => d.id), <String>['a', 'b', 'c']);
      expect(list.hasMore, isFalse);
      expect(http.queries.last['offset'], 2);
    });

    test('keeps what it has when the next page fails', () async {
      const DriverListKind kind = DriverListKind.followers;
      routes['/me/followers'] = driverPageJson(<Map<String, Object?>>[
        driverJson(id: 'a'),
      ], total: 2);
      keep(driverListProvider(kind));
      await container.read(driverListProvider(kind).future);
      routes['/me/followers'] = const NetworkFailure();
      await container.read(driverListProvider(kind).notifier).loadMore();

      final PagedList<ApiDriver> list = container
          .read(driverListProvider(kind))
          .requireValue;
      expect(list.items.single.id, 'a');
      expect(list.failure, isA<ConnectionFailure>());
      expect(list.hasMore, isTrue);
    });

    test("a driver's sessions close with their profile", () async {
      routes['/drivers/driver-1/sessions'] = sharedPageJson(
        <Map<String, Object?>>[sharedSessionJson()],
      );
      keep(sharedSessionListProvider('driver-1'));
      await container.read(sharedSessionListProvider('driver-1').future);
      routes['/drivers/driver-1/sessions'] = const NotFoundFailure();
      await container
          .read(sharedSessionListProvider('driver-1').notifier)
          .refresh();
      expect(
        container.read(sharedSessionListProvider('driver-1')).error,
        isA<NotFoundFailure>(),
      );
    });
  });

  group("another driver's session", () {
    setUp(() {
      routes['/shared/sessions/$sessionId'] = sharedSingleJson(
        sharedSessionJson(),
      );
      routes['/shared/sessions/$sessionId/summary'] = <String, Object?>{
        ...summaryJson(),
        'computed_at': '2026-07-20T15:00:00.000Z',
      };
    });

    test('opens, and nothing of it is written to the phone', () async {
      keep(sharedSessionProvider(_sharedId));
      keep(sessionByIdProvider(_sharedId));
      keep(sessionSummaryFetchProvider(_sharedId));
      await container.read(sharedSessionProvider(_sharedId).future);
      await container.read(sessionSummaryFetchProvider(_sharedId).future);
      await pumpEventQueue();

      final StoredSession? shown = container
          .read(sessionByIdProvider(_sharedId))
          .valueOrNull;
      expect(shown!.trackName, 'Hillside Raceway');
      expect(shown.summary!.isDetailed, isTrue);
      expect(await store.sessionById(_sharedId), isNull);
      expect(await store.sessionById(sessionId), isNull);
      expect(await store.savedKeys(_sharedId), isEmpty);
    });

    test('ends when it can no longer be opened', () async {
      keep(sharedSessionProvider(_sharedId));
      await container.read(sharedSessionProvider(_sharedId).future);
      routes['/shared/sessions/$sessionId'] = const NotFoundFailure();
      await container.read(sharedSessionProvider(_sharedId).notifier).check();

      expect(
        container.read(sharedSessionProvider(_sharedId)).error,
        isA<NotFoundFailure>(),
      );
      expect(
        container.read(sharedSessionCacheProvider).peek(_sharedId),
        isNull,
      );
    });

    test('stays when only the signal is lost', () async {
      keep(sharedSessionProvider(_sharedId));
      await container.read(sharedSessionProvider(_sharedId).future);
      routes['/shared/sessions/$sessionId'] = const NetworkFailure();
      await container.read(sharedSessionProvider(_sharedId).notifier).check();
      expect(
        container.read(sharedSessionProvider(_sharedId)).hasError,
        isFalse,
      );
    });

    test('is forgotten once it is closed', () async {
      final ProviderSubscription<Object?> open = container.listen(
        sharedSessionProvider(_sharedId),
        (_, _) {},
      );
      await container.read(sharedSessionProvider(_sharedId).future);
      open.close();
      await pumpEventQueue();
      expect(
        container.read(sharedSessionCacheProvider).peek(_sharedId),
        isNull,
      );
    });
  });

  group('who can see one of my sessions', () {
    late DriftSessionStore kept;

    setUp(() async {
      final AppDatabase database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      kept = DriftSessionStore(database);
      await kept.upsertSessions(<ApiSession>[session()]);
      container.updateOverrides(<Override>[
        authServiceProvider.overrideWithValue(FakeAuthService()),
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(kept),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ]);
    });

    test("the server's answer is what is kept", () async {
      routes['/sessions/$sessionId/visibility'] = <String, Object?>{
        ...sessionJson(),
        'visibility': 'private',
      };
      keep(sessionAccessProvider(sessionId));
      await container
          .read(sessionAccessProvider(sessionId).notifier)
          .setVisibility(SessionVisibility.private);
      expect(http.writes.single.body, <String, Object?>{
        'visibility': 'private',
      });
      expect(
        (await kept.sessionById(sessionId))!.sharedVisibility,
        SessionVisibility.private,
      );
    });

    test('a refusal changes nothing', () async {
      routes['/sessions/$sessionId/visibility'] = const NetworkFailure();
      keep(sessionAccessProvider(sessionId));
      final SessionVisibility before = (await kept.sessionById(
        sessionId,
      ))!.sharedVisibility;
      await container
          .read(sessionAccessProvider(sessionId).notifier)
          .setVisibility(SessionVisibility.private);
      expect(
        container.read(sessionAccessProvider(sessionId)).failure,
        isA<ConnectionFailure>(),
      );
      expect((await kept.sessionById(sessionId))!.sharedVisibility, before);
    });

    test('sharing by name lists who has it', () async {
      routes['/sessions/$sessionId/shares'] = <String, Object?>{
        'drivers': <Object?>[],
      };
      routes['/sessions/$sessionId/shares/driver-1'] = <String, Object?>{
        'drivers': <Object?>[driverJson()],
      };
      keep(sessionSharesProvider(sessionId));
      await container.read(sessionSharesProvider(sessionId).future);
      await container
          .read(sessionAccessProvider(sessionId).notifier)
          .share('driver-1');
      expect(
        container.read(sessionSharesProvider(sessionId)).requireValue.single.id,
        'driver-1',
      );
    });
  });
}
