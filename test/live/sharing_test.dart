import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/app.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/connectivity/connectivity_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/drift/app_database.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/maps/map_providers.dart';

import '../../integration_test/support/perseus.dart';
import '../../integration_test/support/sharing_flow.dart';
import '../support/fake_app_info_service.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_connectivity_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_track_store.dart';

/// The app's own screens, client and database against a real Perseus, with no
/// phone. Only what a phone supplies is made up: sign-in's plugin, location and
/// the map.
///
/// Skipped without a server. `docs/end-to-end-tests.md` says how to run it.
void main() {
  _RealNetwork.ensureInitialized();

  testWidgets(
    'two drivers follow each other, share, and take it back',
    (WidgetTester tester) => runSharingFlow(
      tester,
      openApp: (PerseusDriver me) async {
        final AppDatabase database = AppDatabase.memory();
        addTearDown(database.close);
        // A phone's, in place of the landscape default.
        const Size phone = Size(412, 892);
        tester.view
          ..physicalSize = phone
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.binding.setSurfaceSize(phone);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              authServiceProvider.overrideWithValue(_SignedIn(me)),
              appDatabaseProvider.overrideWithValue(database),
              appInfoServiceProvider.overrideWithValue(
                const FakeAppInfoService(),
              ),
              connectivityServiceProvider.overrideWithValue(
                FakeConnectivityService(),
              ),
              keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
              locationServiceProvider.overrideWithValue(FakeLocationService()),
              roadMapTileSourceProvider.overrideWith(
                (Ref ref, Brightness brightness) => FakeMapTileSource(),
              ),
            ],
            child: const OrionApp(),
          ),
        );
      },
    ),
    skip: !const bool.fromEnvironment('LIVE_SERVER'),
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// Widget tests answer every request with a 400 unless told not to.
class _RealNetwork extends LiveTestWidgetsFlutterBinding {
  static void ensureInitialized() => _RealNetwork();

  @override
  bool get overrideHttpClient => false;
}

/// Signed in as [driver], with the token the auth emulator gave them.
class _SignedIn extends FakeAuthService {
  _SignedIn(this.driver)
    : super(
        initialUser: AuthUser(
          id: driver.email,
          email: driver.email,
          isEmailVerified: true,
        ),
      );

  final PerseusDriver driver;

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) async =>
      Ok<String?>(driver.token);
}
