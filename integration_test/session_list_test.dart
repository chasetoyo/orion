import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/app.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/location/location_providers.dart';

import '../test/support/fake_auth_service.dart';
import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';

/// A closed, hand-drawn-looking driving line, different for every [seed], as
/// the JSON string a stored config carries.
String _drivingLine(int seed) {
  final math.Random rnd = math.Random(seed);
  final double phase = rnd.nextDouble() * math.pi * 2;
  final double f2 = 1.6 + rnd.nextDouble() * 0.9;
  final double f3 = 2.6 + rnd.nextDouble() * 1.3;
  final double a2 = 0.18 + rnd.nextDouble() * 0.16;
  final double a3 = 0.06 + rnd.nextDouble() * 0.08;
  const int n = 22;
  const double lat0 = 39.23, lng0 = -77.97, scale = 0.004;
  Map<String, double> at(double t) {
    final double r = 1 + a2 * math.sin(f2 * t + phase) + a3 * math.cos(f3 * t);
    return <String, double>{
      'lat': lat0 + math.sin(t) * r * 0.82 * scale,
      'lng': lng0 + math.cos(t) * r * 1.25 * scale,
    };
  }

  const double h = 0.02;
  final List<Map<String, Object?>> points = <Map<String, Object?>>[
    for (int i = 0; i < n; i++)
      <String, Object?>{
        ...at(i / n * math.pi * 2),
        'prev': at(i / n * math.pi * 2 - h),
        'next': at(i / n * math.pi * 2 + h),
      },
  ];
  return jsonEncode(<String, Object?>{'points': points});
}

StoredTrack _track(String id, String name, List<String> layouts, int seed) {
  return storedTrack(
    id: id,
    name: name,
    configs: <StoredTrackConfig>[
      for (int i = 0; i < layouts.length; i++)
        StoredTrackConfig(
          id: '$id-$i',
          trackId: id,
          name: layouts[i],
          isDefault: i == 0,
          official: true,
          length: const Distance.fromMetres(3200),
          sampleDrivingLine: _drivingLine(seed + layouts[i].length),
        ),
    ],
  );
}

StoredSession _session(
  int n,
  String trackId,
  int layout,
  String trackName,
  String layoutName,
  DateTime at, {
  int? bestMs,
  double? score,
  int laps = 12,
  SessionType type = SessionType.circuit,
  bool best = false,
}) {
  return StoredSession(
    id: 's$n',
    userId: 'uid-1',
    trackConfigId: '$trackId-$layout',
    sessionType: type,
    isPersonalBest: best,
    startedAt: at,
    trackName: trackName,
    configName: layoutName,
    summary: bestMs == null
        ? null
        : StoredSessionSummary(
            bestLapMs: bestMs,
            scoreOverall: score,
            lapCount: laps,
          ),
  );
}

/// The session list with enough synthetic history to judge the card: three
/// tracks, five months, a still-scoring session and a free drive.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('session list', (WidgetTester tester) async {
    final List<StoredTrack> tracks = <StoredTrack>[
      _track('ridge', 'Ridgeline Raceway', <String>[
        'Full Course',
        'West Loop',
      ], 3),
      _track('copper', 'Copper Basin Karting', <String>['East Loop'], 11),
      _track('willow', 'Streets of Willow Springs', <String>[
        'Reverse',
        'Full Course',
      ], 27),
    ];
    final List<StoredSession> sessions = <StoredSession>[
      _session(
        1,
        'ridge',
        0,
        'Ridgeline Raceway',
        'Full Course',
        DateTime(2026, 9, 12),
        bestMs: 102187,
        score: 8.1,
        laps: 14,
      ),
      _session(
        2,
        'copper',
        0,
        'Copper Basin Karting',
        'East Loop',
        DateTime(2026, 9, 5),
        bestMs: 48912,
        best: true,
        score: 6.4,
        laps: 22,
      ),
      _session(
        3,
        'ridge',
        0,
        'Ridgeline Raceway',
        'Full Course',
        DateTime(2026, 8, 17),
        bestMs: 101842,
        best: true,
        score: 7.6,
        laps: 16,
      ),
      _session(
        4,
        'willow',
        0,
        'Streets of Willow Springs',
        'Reverse',
        DateTime(2026, 8, 3),
        bestMs: 112200,
        best: true,
        score: 5.2,
      ),
      _session(
        5,
        'ridge',
        1,
        'Ridgeline Raceway',
        'West Loop',
        DateTime(2026, 7, 20),
        bestMs: 69050,
        best: true,
        score: 6.9,
        laps: 8,
      ),
      _session(
        6,
        'ridge',
        0,
        'Ridgeline Raceway',
        'Full Course',
        DateTime(2026, 7, 6),
        bestMs: 103400,
        score: 7.1,
        laps: 10,
      ),
      _session(
        7,
        'copper',
        0,
        'Copper Basin Karting',
        'East Loop',
        DateTime(2026, 6, 22),
        bestMs: 49600,
        score: 5.8,
        laps: 18,
      ),
      _session(
        8,
        'willow',
        1,
        'Streets of Willow Springs',
        'Full Course',
        DateTime(2026, 6, 8),
        bestMs: 104310,
        best: true,
        score: 4.3,
        laps: 8,
      ),
      _session(
        9,
        'ridge',
        0,
        'Ridgeline Raceway',
        'Full Course',
        DateTime(2025, 11, 16),
        bestMs: 106400,
        score: 5.5,
        laps: 9,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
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
          trackStoreProvider.overrideWithValue(FakeTrackStore(tracks)),
          sessionStoreProvider.overrideWithValue(FakeSessionStore(sessions)),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
        ],
        child: const OrionApp(),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();

    await tester.tap(find.text('Sessions').last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('sessions_list');

    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('sessions_list_scrolled');

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 700));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('sessions_list_dark');
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });
}
