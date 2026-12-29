import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/location/location_providers.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';

/// Reproduces the list-scroll behaviour on the Tracks tab: what moves, what
/// stays, and what the search bar does on the way back up.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tracks tab scroll', (WidgetTester tester) async {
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
          trackStoreProvider.overrideWithValue(
            FakeTrackStore(<StoredTrack>[
              for (int i = 0; i < 30; i++)
                storedTrack(id: 't$i', name: 'Circuit ${i + 1}'),
            ]),
          ),
          sessionStoreProvider.overrideWithValue(FakeSessionStore()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
        ],
        child: const OrionApp(),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();

    await tester.tap(find.text('Tracks').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('t1_top');

    final Finder list = find.byType(CustomScrollView).last;

    // Hold a pull-down at the very top: what moves with the rubber band?
    final TestGesture pull = await tester.startGesture(tester.getCenter(list));
    await pull.moveBy(const Offset(0, 40));
    await pull.moveBy(const Offset(0, 120));
    await tester.pump(const Duration(milliseconds: 50));
    await binding.takeScreenshot('t0_pull_down_at_top');
    await pull.up();
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 60));
    await binding.takeScreenshot('t2_scrolling_down');
    await tester.pumpAndSettle();
    await binding.takeScreenshot('t3_scrolled_down');

    await tester.drag(list, const Offset(0, 60));
    for (int i = 1; i <= 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await binding.takeScreenshot('t4_up_$i');
    }
    await tester.pumpAndSettle();

    await tester.fling(list, const Offset(0, -6000), 4000);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('t5_bottom');
  });
}
