import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';

import 'driven_laps.dart';
import 'fake_session_store.dart';
import 'fake_track_store.dart';
import 'saved_session_seeds.dart';
import 'scripted_http_service.dart';
import 'session_fixtures.dart';

/// Eleven laps of the made-up [Circuit] with everything Perseus would have
/// worked out from them, for the screens that show a scored session.
///
/// Lap 9 is the best. Lap 5 was behind traffic, so it is charted and left out
/// of every average.
class ScoredSession {
  static final Circuit _circuit = Circuit();

  static const int bestLap = 9;
  static const int trafficLap = 5;

  /// How much of its speed each lap gives away in which turn.
  static const Map<int, Map<int, double>> _slow = <int, Map<int, double>>{
    1: <int, double>{1: 0.30, 2: 0.26, 3: 0.14, 4: 0.30, 5: 0.16, 6: 0.12},
    2: <int, double>{1: 0.24, 2: 0.26, 3: 0.12, 4: 0.26, 5: 0.12, 6: 0.10},
    3: <int, double>{1: 0.22, 2: 0.22, 3: 0.14, 4: 0.22, 5: 0.10, 6: 0.06},
    4: <int, double>{1: 0.20, 2: 0.18, 3: 0.08, 4: 0.24, 5: 0.08, 6: 0.04},
    5: <int, double>{1: 0.20, 2: 0.60, 3: 0.60, 4: 0.60, 5: 0.30, 6: 0.10},
    6: <int, double>{1: 0.16, 2: 0.18, 3: 0.06, 4: 0.20, 5: 0.10, 6: 0.06},
    7: <int, double>{1: 0.02, 2: 0.16, 3: 0.08, 4: 0.18, 5: 0.06, 6: 0.02},
    8: <int, double>{1: 0.10, 2: 0.10, 3: 0.04, 4: 0.02, 5: 0.08, 6: 0.04},
    9: <int, double>{1: 0.08, 2: 0.04, 3: 0.02, 4: 0.14, 5: 0.02},
    10: <int, double>{1: 0.12, 2: 0.10, 3: 0.06, 4: 0.12, 5: 0.06, 6: 0.04},
    11: <int, double>{1: 0.14, 2: 0.12, 3: 0.10, 4: 0.16, 5: 0.04, 6: 0.06},
  };

  static int lapMs(int lap) => _circuit.durationMs(_slow[lap]!);

  /// Four sectors of the same length. Milliseconds from the start line to
  /// where each of a lap's sectors begins, then to the finish.
  static List<int> _splits(int lap) => <int>[
    for (int i = 0; i <= 4; i++)
      (_circuit.secondsTo(_circuit.lengthM * i / 4, _slow[lap]!) * 1000)
          .round(),
  ];

  static int sectorMs(int lap, int index) =>
      _splits(lap)[index + 1] - _splits(lap)[index];

  static Iterable<int> get cleanLaps =>
      _slow.keys.where((int lap) => lap != trafficLap);

  static int bestSectorMs(int index) => cleanLaps
      .map((int lap) => sectorMs(lap, index))
      .reduce((int a, int b) => a < b ? a : b);

  static int get optimalMs => <int>[
    for (int i = 0; i < 4; i++) bestSectorMs(i),
  ].reduce((int a, int b) => a + b);

  static StoredSessionSummary get summary => StoredSessionSummary(
    isDetailed: true,
    bestLapMs: lapMs(bestLap),
    theoreticalBestMs: optimalMs,
    paceReferenceMs: lapMs(bestLap) + 840,
    paceReferenceSource: PaceReferenceSource.personalBestVehicle,
    peakG: 1.18,
    scorePace: 5.8,
    scoreConsistency: 8.9,
    scoreControl: 7.0,
    controlGripScore: 6.2,
    controlSmoothScore: 8.2,
    scoreExecution: 6.8,
    scoreImprovement: 8.4,
    scoreOverall: 7.0,
    scoreConfidence: 0.9,
    segmentCount: 4,
  );

  /// Best laps of six days here, the last being this session's. That day has
  /// two sessions.
  static Map<String, Object?> _progress() => <String, Object?>{
    'track_config_id': trackConfigId,
    'points': <Map<String, Object?>>[
      for (final (int i, (DateTime at, int overMs)) in <(DateTime, int)>[
        (DateTime(2025, 3, 9, 10), 4200),
        (DateTime(2025, 5, 17, 11), 3700),
        (DateTime(2025, 7, 5, 9), 2100),
        (DateTime(2025, 9, 20, 14), 1500),
        (DateTime(2025, 11, 2, 13), 840),
        (DateTime(2025, 12, 28, 9, 30), 1100),
        (DateTime(2025, 12, 28, 14), 0),
      ].indexed)
        <String, Object?>{
          'session_id': overMs == 0 ? sessionId : 'earlier-$i',
          'session_date': at.toUtc().toIso8601String(),
          'best_lap_ms': lapMs(bestLap) + overMs,
          'lap_id': 'best-$i',
          'clean_lap_count': 8,
        },
    ],
  };

  static Map<String, Object?> _segments() => <String, Object?>{
    'session_id': sessionId,
    'segment_count': 4,
    'segment_source': 'split_lines',
    'segments': <Map<String, Object?>>[
      for (final int lap in _slow.keys)
        for (int i = 0; i < 4; i++)
          <String, Object?>{
            'id': 'segment-$lap-$i',
            'lap_id': 'lap-$lap',
            'session_id': sessionId,
            'lap_number': lap,
            'segment_index': i,
            'entry_offset_ms': _splits(lap)[i],
            'duration_ms': sectorMs(lap, i),
          },
    ],
  };

  static Map<String, Object?> _corners() => <String, Object?>{
    'session_id': sessionId,
    'corner_count': 6,
    'corners': <Map<String, Object?>>[
      for (final int lap in _slow.keys)
        for (int turn = 1; turn <= 6; turn++)
          <String, Object?>{
            'id': 'corner-$lap-$turn',
            'lap_id': 'lap-$lap',
            'session_id': sessionId,
            'lap_number': lap,
            'corner_index': turn - 1,
            'min_speed_mph': 62.6 * (1 - (_slow[lap]![turn] ?? 0)),
          },
    ],
    'summaries': <Map<String, Object?>>[],
  };

  static Map<String, Object?> get routes => <String, Object?>{
    '/me/progress': _progress(),
    '/segments': _segments(),
    '/corners': _corners(),
    '/analysis/gg': ggJson()..['rotation_rad'] = 0.0,
  };

  /// What a `ProviderScope` needs to show it. [current] and [routes] replace
  /// the defaults.
  static Future<List<Override>> overrides({
    StoredSessionSummary? current,
    Map<String, Object?>? routes,
  }) async {
    final FakeSessionStore store = FakeSessionStore(<StoredSession>[
      storedSession(
        id: sessionId,
        trackConfigId: trackConfigId,
        startedAt: DateTime(2025, 12, 28, 14),
        summary: current ?? summary,
      ),
    ]);
    ApiLap lap(int number, LapQuality quality, int? durationMs) => ApiLap(
      id: 'lap-$number',
      sessionId: sessionId,
      lapNumber: number,
      quality: quality,
      durationMs: durationMs,
    );
    await store.seedLaps(sessionId, <ApiLap>[
      lap(0, LapQuality.out, 120_000),
      for (final int number in _slow.keys)
        lap(
          number,
          number == trafficLap ? LapQuality.traffic : LapQuality.clean,
          lapMs(number),
        ),
      // Never closed.
      lap(12, LapQuality.unclassified, null),
    ]);
    for (final MapEntry<int, Map<int, double>> driven in _slow.entries) {
      await store.seedSamples(sessionId, driven.key, <ApiTelemetrySample>[
        for (final StoredSample s in _circuit.lap(
          driven.key,
          slow: driven.value,
          startS: driven.key * 100,
          session: sessionId,
        ))
          ApiTelemetrySample(
            id: s.id,
            sessionId: sessionId,
            elapsedS: s.elapsedS,
            lat: s.lat,
            lng: s.lng,
            gpsUpdate: true,
            speedMph: s.speedMph,
            accelX: s.accelX,
            // Most sideways where it is slowest, as a corner is.
            accelY: (107 - s.speedMph) / 45,
          ),
      ]);
    }
    return <Override>[
      sessionStoreProvider.overrideWithValue(store),
      trackStoreProvider.overrideWithValue(
        FakeTrackStore(<StoredTrack>[
          StoredTrack(
            id: 'track',
            name: 'Summit Point',
            official: true,
            types: const <TrackType>[],
            configs: <StoredTrackConfig>[_circuit.config(id: trackConfigId)],
          ),
        ]),
      ),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(
          <Object?>[],
          routes: routes ?? ScoredSession.routes,
        ),
      ),
      keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
    ];
  }
}
