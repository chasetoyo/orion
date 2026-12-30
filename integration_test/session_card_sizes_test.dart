import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/summary/summary_card.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/location/location_providers.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import '../test/support/scripted_http_service.dart';
import '../test/support/session_fixtures.dart';

StoredSession _session(int n, StoredSessionSummary? summary) {
  return StoredSession(
    id: 's$n',
    userId: 'uid-1',
    trackConfigId: 'ridge-0',
    sessionType: SessionType.circuit,
    startedAt: DateTime(2026, 9, 20 - n),
    trackName: 'Ridgeline Raceway',
    configName: 'Full Course',
    summary: summary,
  );
}

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('best lap card is full width without an optimal lap', (
    WidgetTester tester,
  ) async {
    final List<StoredSession> sessions = <StoredSession>[
      // Normal: best lap, optimal lap.
      _session(
        1,
        const StoredSessionSummary(
          bestLapMs: 102187,
          theoreticalBestMs: 101500,
          scoreOverall: 8.1,
          lapCount: 14,
        ),
      ),
      // Imported-like: no optimal lap.
      _session(
        2,
        const StoredSessionSummary(
          bestLapMs: 103000,
          scoreOverall: 7.0,
          lapCount: 10,
        ),
      ),
      // Imported-like: scored, but no best lap at all.
      _session(3, const StoredSessionSummary(scoreOverall: 6.0, lapCount: 0)),
    ];
    final List<Override> overrides = <Override>[
      accountCheckProvider.overrideWith((_) => true),
      authServiceProvider.overrideWithValue(
        FakeAuthService(
          initialUser: const AuthUser(
            id: 'uid-1',
            email: 'driver@example.com',
            displayName: 'Chase Toyo',
            isEmailVerified: true,
          ),
        ),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[
          storedTrack(
            id: 'ridge',
            name: 'Ridgeline Raceway',
            configs: <StoredTrackConfig>[
              const StoredTrackConfig(
                id: 'ridge-0',
                trackId: 'ridge',
                name: 'Full Course',
                isDefault: true,
                official: true,
                length: Distance.fromMetres(3200),
              ),
            ],
          ),
        ]),
      ),
      sessionStoreProvider.overrideWithValue(FakeSessionStore(sessions)),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(
          <Object?>[summaryComputingJson()],
          routes: <String, Object?>{
            '/opportunities': emptyOpportunitiesJson(),
            '/tracks': <String, Object?>{'tracks': <Object?>[]},
            '/sessions/changes': sessionChangesJson(),
          },
        ),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const OrionApp()),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();

    await tester.tap(find.text('Sessions').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('card_sizes_list');

    // Mounted directly: a screenshot taken straight after a route push catches
    // the slide, not the settled page.
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const SessionSummaryScreen(sessionId: 's2'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('card_sizes_summary');

    final double screen =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final Finder card = find
        .ancestor(
          of: find.text('Driver score'),
          matching: find.byType(SummaryCard),
        )
        .first;
    expect(tester.getSize(card).width, greaterThan(screen * 0.8));
  });
}
