import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/location/location_providers.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';

/// Captures the tab bar's selection pill partway through a switch.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tab bar slides between tabs', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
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
          locationServiceProvider.overrideWithValue(FakeLocationService()),
        ],
        child: const OrionApp(),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();

    // The shell opens on Timer, in the middle.
    await tester.tap(find.text('Tracks').last);
    await tester.pump(const Duration(milliseconds: 90));
    await binding.takeScreenshot('tabbar_a_mid');
    await tester.pumpAndSettle();
    // The engine renders in real time; give it a beat to draw the last frame.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    await tester.pump();
    await binding.takeScreenshot('tabbar_b_tracks');

    await tester.tap(find.text('Sessions').last);
    await tester.pump(const Duration(milliseconds: 90));
    await binding.takeScreenshot('tabbar_c_mid_back');
    await tester.pumpAndSettle();
  });
}
