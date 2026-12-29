import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import 'support/live_server.dart';

/// Walks the signed-in shell on a real simulator, screenshotting each tab.
/// Run with `flutter drive` — see test_driver/integration_test.dart.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('screenshot each shell tab', (WidgetTester tester) async {
    await pumpOrionApp(
      tester,
      mock: <Override>[
        accountCheckProvider.overrideWith((_) => true),
        authServiceProvider.overrideWithValue(
          FakeAuthService(
            initialUser: const AuthUser(
              id: 'uid-1',
              email: 'driver@example.com',
              displayName: 'Test Driver',
              isEmailVerified: true,
            ),
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        trackStoreProvider.overrideWithValue(FakeTrackStore()),
        sessionStoreProvider.overrideWithValue(FakeSessionStore()),
      ],
      always: <Override>[
        locationServiceProvider.overrideWithValue(FakeLocationService()),
      ],
    );
    expect(find.byType(HomeShell), findsOneWidget);

    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('01_timer');

    for (final (int i, String label) in <(int, String)>[
      (2, 'Sessions'),
      (3, 'Tracks'),
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('0${i}_${label.toLowerCase()}');
    }
  });
}
