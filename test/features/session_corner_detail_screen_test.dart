import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/presentation/session_corner_detail_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/apex_ruler.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';
import '../support/track_fixtures.dart';

const String _configId = 'config-1';
const GeoPoint _summit = GeoPoint(latitude: 39.2360, longitude: -77.9713);

void main() {
  Widget host({bool withDrivingLine = true, bool withCorners = true}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[
            storedSession(id: sessionId, trackConfigId: _configId),
          ]),
        ),
        trackStoreProvider.overrideWithValue(
          FakeTrackStore(<StoredTrack>[
            storedTrack(
              id: 'track-1',
              name: 'Summit Point',
              center: _summit,
              configs: <StoredTrackConfig>[
                StoredTrackConfig(
                  id: _configId,
                  trackId: 'track-1',
                  name: 'Club',
                  isDefault: true,
                  official: true,
                  corners: withCorners ? jsonEncode(cornersJson) : null,
                  sampleDrivingLine: withDrivingLine
                      ? jsonEncode(sampleDrivingLineJson)
                      : null,
                ),
              ],
            ),
          ]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{'/corners': sessionCornersJson()},
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionCornerDetailScreen(
          sessionId: sessionId,
          cornerIndex: 2,
        ),
      ),
    );
  }

  testWidgets('apex speed and brake point are paired best against typical', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Twice each: once in the best-against-typical pair, once in the lap row
    // that set it.
    expect(find.text('46 mph'), findsWidgets); // best apex
    expect(find.text('42 mph'), findsWidgets); // typical apex
    expect(find.text('4 mph down'), findsOneWidget);
    // The brake-point pair is what explains the apex speed: an early brake
    // point with a low apex is a different mistake from a late one, and only
    // the second is fixed by braking later.
    expect(find.textContaining('later on your best lap'), findsWidgets);
  });

  testWidgets("the driver's apex is drawn against the layout's", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final ApexRuler ruler = tester.widget<ApexRuler>(find.byType(ApexRuler));
    // Both laps' apexes, against a single authored one — the gap between
    // them is itself the coaching, and neither mark means anything alone.
    expect(ruler.driverApexesM, <double>[1284.5, 1301.0]);
    expect(find.text('Your apex'), findsOneWidget);
    expect(find.text("The layout's apex"), findsOneWidget);
  });

  testWidgets('no racing line means no apex comparison, not a lone marker', (
    WidgetTester tester,
  ) async {
    // `apex_distance_m` is metres along the racing line; without one there is
    // no shared axis to place the layout's apex on, so a ruler here would
    // compare the driver against nothing.
    await tester.pumpWidget(host(withDrivingLine: false));
    await tester.pumpAndSettle();

    expect(find.byType(ApexRuler), findsNothing);
    // The rest of the corner still renders — none of it depended on the line.
    expect(find.text('46 mph'), findsWidgets);
  });

  testWidgets('a layout with no authored corners draws no ruler', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(withCorners: false));
    await tester.pumpAndSettle();

    expect(find.byType(ApexRuler), findsNothing);
  });

  testWidgets('the throttle proxy is labelled as inferred', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('Estimated from acceleration'),
      200,
    );

    // `exit_accel_time_ms` is time under sustained positive longitudinal
    // acceleration, not throttle. Presenting it as throttle would be a
    // measurement the car never gave.
    expect(find.textContaining('Estimated from acceleration'), findsOneWidget);
  });
}
