import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/presentation/session_delta_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/links/link_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/widgets/rl_delta_chart.dart';
import 'package:orion/widgets/rl_empty_state.dart';

import '../support/fake_link_service.dart';
import '../support/fake_map_tile_source.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';
import '../support/track_fixtures.dart';

const String _configId = 'config-1';
const GeoPoint _summit = GeoPoint(latitude: 39.2360, longitude: -77.9713);

StoredTrackConfig _config({bool withDrivingLine = true}) => StoredTrackConfig(
  id: _configId,
  trackId: 'track-1',
  name: 'Club',
  isDefault: true,
  official: true,
  startLine: jsonEncode(startLineJson),
  corners: jsonEncode(cornersJson),
  sampleDrivingLine: withDrivingLine ? jsonEncode(sampleDrivingLineJson) : null,
);

void main() {
  Widget host({
    required Object? deltaResponse,
    bool withDrivingLine = true,
    String? trackConfigId = _configId,
  }) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[
            storedSession(id: sessionId, trackConfigId: trackConfigId),
          ]),
        ),
        trackStoreProvider.overrideWithValue(
          FakeTrackStore(<StoredTrack>[
            storedTrack(
              id: 'track-1',
              name: 'Summit Point',
              center: _summit,
              configs: <StoredTrackConfig>[
                _config(withDrivingLine: withDrivingLine),
              ],
            ),
          ]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              '/delta': deltaResponse,
              '/laps': <Object?>[],
            },
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        mapTileSourceProvider.overrideWithValue(FakeMapTileSource()),
        linkServiceProvider.overrideWithValue(FakeLinkService()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionDeltaScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('a lap against the session best draws the trace', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(deltaResponse: deltaJson()));
    await tester.pumpAndSettle();

    expect(find.byType(RlDeltaChart), findsOneWidget);
    expect(find.text('Lap 7'), findsWidgets);
    expect(find.text('vs session best'), findsOneWidget);
    // The final cumulative delta over the shared distance: +44 ms, behind.
    expect(find.text('0.04s behind over the shared distance'), findsOneWidget);
  });

  testWidgets('a layout with no racing line is refused before the request', (
    WidgetTester tester,
  ) async {
    // No `/delta` answer is scripted at all: if the screen asked, the
    // scripted transport would throw. The point is that it must not ask — the
    // app already holds the layout and knows the answer.
    await tester.pumpWidget(host(deltaResponse: null, withDrivingLine: false));
    await tester.pumpAndSettle();

    expect(find.byType(RlDeltaChart), findsNothing);
    expect(
      find.textContaining('This layout has no racing line'),
      findsOneWidget,
    );
    // Distinct from a network error, which would send a driver looking for a
    // problem that is not there.
    expect(find.text('Something went wrong'), findsNothing);
  });

  testWidgets('an unknown layout still tries the request', (
    WidgetTester tester,
  ) async {
    // A session with no configuration, or a catalogue that hasn't cached one
    // yet, is "we don't know" — and hiding a working feature from someone
    // whose track list is merely cold would be the worse mistake.
    await tester.pumpWidget(
      host(deltaResponse: deltaJson(), trackConfigId: null),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RlDeltaChart), findsOneWidget);
  });

  testWidgets('an unusable comparison says so without blaming the network', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        deltaResponse: const ServerFailure(
          statusCode: 400,
          serverMessage: 'invalid request',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining("don't cover the same stretch of track"),
      findsOneWidget,
    );
  });

  testWidgets('no clean lap to compare is its own message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(deltaResponse: const NotFoundFailure()));
    await tester.pumpAndSettle();

    expect(find.text('Not enough clean laps to compare.'), findsOneWidget);
  });

  testWidgets('a transport failure reads as one', (WidgetTester tester) async {
    await tester.pumpWidget(host(deltaResponse: const NetworkFailure()));
    await tester.pumpAndSettle();

    expect(find.byType(RlEmptyState), findsOneWidget);
    expect(find.textContaining('no racing line'), findsNothing);
  });

  testWidgets('a personal-best reference from another session is flagged', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> fromElsewhere = deltaJson()
      ..['reference'] = <String, Object?>{
        'lap_id': 'lap-99',
        'lap_number': 4,
        'session_id': 'a-much-older-session',
        'duration_ms': 87_100,
        'source': 'personal_best',
      };

    await tester.pumpWidget(host(deltaResponse: fromElsewhere));
    await tester.pumpAndSettle();

    expect(find.text('vs your personal best'), findsOneWidget);
    // It is no longer "against today" — it is "against my record", and that
    // changes what the trace means.
    expect(
      find.text('This reference comes from an earlier session.'),
      findsOneWidget,
    );
  });
}
