import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/session_auto_sync.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ScriptedHttpService startWith({AuthUser? user = _user}) {
    final ScriptedHttpService http = ScriptedHttpService(
      <Object?>[],
      routes: <String, Object?>{'/sessions/changes': sessionChangesJson()},
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        httpServiceProvider.overrideWithValue(http),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        authServiceProvider.overrideWithValue(
          FakeAuthService(initialUser: user),
        ),
      ],
    );
    addTearDown(container.dispose);
    // As HomeShell does: a lasting listener keeps it alive.
    container.listen<void>(sessionAutoSyncProvider, (void _, void _) {});
    return http;
  }

  test('syncs when the signed-in frame starts', () async {
    final ScriptedHttpService http = startWith();
    await pumpEventQueue();

    expect(http.paths, <String>['/api/v1/sessions/changes']);
  });

  test(
    'a return to the foreground inside the cooldown does not sync again',
    () async {
      final ScriptedHttpService http = startWith();
      await pumpEventQueue();

      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.paused,
      );
      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await pumpEventQueue();

      expect(http.paths, hasLength(1));
    },
  );

  test('nothing is fetched while signed out', () async {
    final ScriptedHttpService http = startWith(user: null);
    await pumpEventQueue();

    expect(http.paths, isEmpty);
  });
}
