import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/score_drilldown_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/time_lost_screen.dart';
import 'package:orion/features/sessions/presentation/turns_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../test/support/fake_session_store.dart';
import '../test/support/fake_track_store.dart';
import '../test/support/saved_session_seeds.dart';
import '../test/support/scripted_http_service.dart';
import '../test/support/session_fixtures.dart';

/// High Plains Raceway's driving line from Perseus' seed: each point, then its
/// two handles, as latitude and longitude.
const List<List<double>> _line = <List<double>>[
  <double>[
    39.734761,
    -103.892952,
    39.734819,
    -103.893359,
    39.734704,
    -103.892544,
  ],
  <double>[
    39.734906,
    -103.891755,
    39.734650,
    -103.891970,
    39.735161,
    -103.891541,
  ],
  <double>[
    39.735863,
    -103.891106,
    39.735566,
    -103.891385,
    39.736160,
    -103.890827,
  ],
  <double>[
    39.735718,
    -103.890076,
    39.736044,
    -103.890135,
    39.735392,
    -103.890017,
  ],
  <double>[
    39.734514,
    -103.890221,
    39.734852,
    -103.890017,
    39.734175,
    -103.890425,
  ],
  <double>[
    39.733903,
    -103.892179,
    39.733895,
    -103.891632,
    39.733911,
    -103.892726,
  ],
  <double>[
    39.734039,
    -103.899507,
    39.734039,
    -103.899244,
    39.734039,
    -103.899770,
  ],
  <double>[
    39.734543,
    -103.901030,
    39.734039,
    -103.900628,
    39.735046,
    -103.901433,
  ],
  <double>[
    39.735194,
    -103.901851,
    39.735141,
    -103.901363,
    39.735248,
    -103.902339,
  ],
  <double>[
    39.734625,
    -103.903230,
    39.734844,
    -103.902887,
    39.734407,
    -103.903573,
  ],
  <double>[
    39.734072,
    -103.904668,
    39.733874,
    -103.904244,
    39.734240,
    -103.905026,
  ],
  <double>[
    39.734695,
    -103.904603,
    39.734559,
    -103.904737,
    39.734831,
    -103.904469,
  ],
  <double>[
    39.736042,
    -103.903297,
    39.735881,
    -103.903485,
    39.736676,
    -103.902558,
  ],
  <double>[
    39.736001,
    -103.901012,
    39.736397,
    -103.901516,
    39.735605,
    -103.900508,
  ],
  <double>[
    39.735098,
    -103.899564,
    39.734916,
    -103.899977,
    39.735255,
    -103.899207,
  ],
  <double>[
    39.735857,
    -103.899650,
    39.735729,
    -103.899558,
    39.736123,
    -103.899840,
  ],
  <double>[
    39.736752,
    -103.899795,
    39.736405,
    -103.899886,
    39.737098,
    -103.899703,
  ],
  <double>[
    39.737751,
    -103.900000,
    39.737545,
    -103.899839,
    39.737957,
    -103.900161,
  ],
  <double>[
    39.738724,
    -103.900134,
    39.738370,
    -103.900418,
    39.739079,
    -103.899850,
  ],
  <double>[
    39.739834,
    -103.898750,
    39.739756,
    -103.899120,
    39.739936,
    -103.898270,
  ],
  <double>[
    39.739281,
    -103.898063,
    39.739665,
    -103.897967,
    39.739052,
    -103.898121,
  ],
  <double>[
    39.738357,
    -103.898712,
    39.738769,
    -103.898560,
    39.737936,
    -103.898869,
  ],
  <double>[
    39.736476,
    -103.898621,
    39.737144,
    -103.898764,
    39.736150,
    -103.898551,
  ],
  <double>[
    39.735993,
    -103.897806,
    39.736175,
    -103.898031,
    39.735812,
    -103.897581,
  ],
  <double>[
    39.735383,
    -103.896889,
    39.735494,
    -103.897586,
    39.735272,
    -103.896191,
  ],
];

/// Each lap's time and its first three sectors, in milliseconds.
const Map<int, (int, List<int>, String)> _laps =
    <int, (int, List<int>, String)>{
      1: (138260, <int>[33267, 37183, 34650], 'clean'),
      2: (150524, <int>[32540, 37400, 39900], 'clean'),
      3: (157263, <int>[40617, 40400, 36200], 'clean'),
      4: (136933, <int>[33920, 37383, 33400], 'clean'),
      5: (151620, <int>[33120, 40500, 37900], 'clean'),
      6: (177700, <int>[51200, 41200, 38400], 'clean'),
      7: (160496, <int>[54450, 37150, 34900], 'incident'),
      8: (142983, <int>[33704, 36800, 36400], 'clean'),
      9: (174821, <int>[36154, 41217, 37050], 'in'),
    };

List<int> _sectors(int lap) {
  final (int total, List<int> three, _) = _laps[lap]!;
  return <int>[...three, total - three.reduce((int a, int b) => a + b)];
}

/// The line walked at even steps of distance, from the start line.
final List<(double, double)> _road = () {
  final List<(double, double)> fine = <(double, double)>[];
  for (int i = 0; i < _line.length; i++) {
    final List<double> a = _line[i];
    final List<double> b = _line[(i + 1) % _line.length];
    for (int k = 0; k < 40; k++) {
      final double t = k / 40;
      final double u = 1 - t;
      double at(int axis) =>
          u * u * u * a[axis] +
          3 * u * u * t * a[4 + axis] +
          3 * u * t * t * b[2 + axis] +
          t * t * t * b[axis];
      fine.add((at(0), at(1)));
    }
  }
  final List<double> metres = <double>[0];
  for (int i = 1; i < fine.length; i++) {
    metres.add(metres.last + _apart(fine[i - 1], fine[i]));
  }
  int at = 0;
  return <(double, double)>[
    for (int i = 0; i < 1000; i++)
      () {
        final double m = metres.last * i / 1000;
        while (metres[at + 1] < m) {
          at++;
        }
        final double t = (m - metres[at]) / (metres[at + 1] - metres[at]);
        return (
          fine[at].$1 + (fine[at + 1].$1 - fine[at].$1) * t,
          fine[at].$2 + (fine[at + 1].$2 - fine[at].$2) * t,
        );
      }(),
  ];
}();

double _apart((double, double) a, (double, double) b) {
  final double north = (b.$1 - a.$1) * 111320;
  final double east = (b.$2 - a.$2) * 111320 * math.cos(39.735 * math.pi / 180);
  return math.sqrt(north * north + east * east);
}

/// A lap at the speed each bend allows, stretched to its sector times.
/// Numbered [as] another lap when given.
List<ApiTelemetrySample> _drive(int lap, {int? as}) {
  final int n = _road.length;
  final double step = _apart(_road[10], _road[11]);
  double heading(int i) {
    final (double, double) a = _road[i % n];
    final (double, double) b = _road[(i + 6) % n];
    return math.atan2((b.$2 - a.$2) * 0.769, b.$1 - a.$1);
  }

  final List<double> bend = <double>[
    for (int i = 0; i < n; i++)
      () {
        double turn = heading(i) - heading(i - 6 + n);
        while (turn > math.pi) {
          turn -= 2 * math.pi;
        }
        while (turn < -math.pi) {
          turn += 2 * math.pi;
        }
        return turn / (6 * step);
      }(),
  ];
  final List<double> v = <double>[
    for (final double k in bend)
      math.min(52, math.sqrt(9.5 / math.max(k.abs(), 0.001))),
  ];
  for (int pass = 0; pass < 2; pass++) {
    for (int i = 0; i < n; i++) {
      final double from = v[(i - 1 + n) % n];
      v[i] = math.min(v[i], math.sqrt(from * from + 2 * 3.2 * step));
    }
    for (int i = n - 1; i >= 0; i--) {
      final double to = v[(i + 1) % n];
      v[i] = math.min(v[i], math.sqrt(to * to + 2 * 7.5 * step));
    }
  }
  final List<int> sectors = _sectors(lap);
  final List<double> clock = <double>[0];
  for (int s = 0; s < 4; s++) {
    final int from = n * s ~/ 4;
    final int to = n * (s + 1) ~/ 4;
    double raw = 0;
    for (int i = from; i < to; i++) {
      raw += step / v[i];
    }
    final double slower = sectors[s] / 1000 / raw;
    for (int i = from; i < to; i++) {
      v[i] /= slower;
      clock.add(clock.last + step / v[i]);
    }
  }
  final double start = 200.0 * lap;
  return <ApiTelemetrySample>[
    for (int i = 0; i <= n; i += 2)
      ApiTelemetrySample.fromJson(
        sampleJson(
          elapsedS: start + clock[i],
          lat: _road[i % n].$1,
          lng: _road[i % n].$2,
          lapNumber: as ?? lap,
          speedMph: v[i % n] * 2.237,
          accelY: v[i % n] * v[i % n] * bend[i % n] / 9.81,
          accelX: (v[(i + 4) % n] - v[i % n]) * v[i % n] / (4 * step) / 9.81,
        ),
      ),
  ];
}

/// The way through a session's laps on a real simulator: the summary, the lap
/// table, one lap's replay, and that lap set against another. Screenshots land
/// in `build/screenshots/laps_*` when run through `flutter drive`.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const String layout = 'high-plains-full';
  const String older = 'older-session';

  // `--dart-define=THEME=dark` or `light` walks one of them.
  const String only = String.fromEnvironment('THEME');
  for (final bool dark in <bool>[
    if (only != 'light') true,
    if (only != 'dark') false,
  ]) {
    final String theme = dark ? 'dark' : 'light';

    testWidgets('laps, replayed and compared, $theme', (
      WidgetTester tester,
    ) async {
      final FakeSessionStore store = FakeSessionStore(<StoredSession>[
        for (final (String id, DateTime at, int best, double score)
            in <(String, DateTime, int, double)>[
              (sessionId, DateTime(2026, 12, 19, 14, 5), 136933, 6.9),
              (older, DateTime(2026, 10, 3, 10, 40), 134870, 7.4),
              ('oldest', DateTime(2026, 8, 22, 9, 15), 141210, 5.8),
            ])
          storedSession(
            id: id,
            trackName: 'High Plains Raceway',
            configName: 'Full',
            trackConfigId: layout,
            startedAt: at,
            summary: StoredSessionSummary(
              bestLapMs: best,
              scoreOverall: score,
              scoreConfidence: 0.9,
            ),
          ),
      ]);
      await store.upsertSummary(
        sessionId,
        ApiSessionSummary.fromJson(
          summaryJson(
            overrides: <String, Object?>{
              'best_lap_ms': 136933,
              'theoretical_best_ms': 134970,
              'pace_reference_ms': 134870,
              'peak_g': 1.08,
              'score_control': 6.9,
              'control_grip_score': 6.1,
              'control_smooth_score': 7.7,
            },
          ),
        ),
      );
      List<ApiLap> laps(int offMs) => <ApiLap>[
        for (final MapEntry<int, (int, List<int>, String)> lap in _laps.entries)
          ApiLap.fromJson(
            lapJson(
              lapNumber: lap.key,
              id: 'lap-${lap.key}-$offMs',
              durationMs: lap.value.$1 + offMs,
              quality: lap.value.$3,
            ),
          ),
        ApiLap.fromJson(lapJson(lapNumber: 10, id: 'in-$offMs', quality: 'in')),
      ];
      // A lap that put every best sector together.
      await store.upsertSummary(
        older,
        ApiSessionSummary.fromJson(
          summaryJson(
            overrides: <String, Object?>{
              'best_lap_ms': 134870,
              'theoretical_best_ms': 134870,
              'score_execution': 10.0,
              'score_overall': 7.4,
            },
          ),
        ),
      );
      await store.seedLaps(sessionId, laps(0));
      await store.seedLaps(older, laps(134870 - 136933));
      for (final int lap in <int>[1, 2, 3, 4, 5, 6, 8]) {
        await store.seedSamples(sessionId, lap, _drive(lap));
      }
      await store.seedSamples(older, 4, _drive(1, as: 4));
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString('playback.channels', '["speed","accelY","accelX"]');

      final Map<String, Object?> segments = <String, Object?>{
        'session_id': sessionId,
        'segment_count': 4,
        'segment_source': 'split_lines',
        'segments': <Object?>[
          for (final int lap in _laps.keys)
            for (final (int i, int ms) in _sectors(lap).indexed)
              <String, Object?>{
                'lap_number': lap,
                'segment_index': i,
                'entry_offset_ms': _sectors(
                  lap,
                ).take(i).fold<int>(0, (int a, int b) => a + b),
                'duration_ms': ms,
              },
        ],
      };
      final Map<String, Object?> gg = ggJson()..['peak_g'] = 1.08;
      const List<double> reach = <double>[
        0.40, 0.70, 0.70, 1.13, 1.13, 1.04, 1.04, 1.01, //
        1.01, 0.85, 0.85, 1.14, 1.14, 0.93, 0.93, 0.40,
      ];
      for (final (int i, Object? sector)
          in (gg['sectors']! as List<Object?>).indexed) {
        (sector! as Map<String, Object?>)['envelope_g'] = reach[i];
      }

      Widget host(Widget home) => ProviderScope(
        key: UniqueKey(),
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(store),
          trackStoreProvider.overrideWithValue(
            FakeTrackStore(<StoredTrack>[
              storedTrack(
                id: 'high-plains',
                name: 'High Plains Raceway',
                configs: <StoredTrackConfig>[
                  StoredTrackConfig(
                    id: layout,
                    trackId: 'high-plains',
                    name: 'Full',
                    isDefault: true,
                    official: true,
                    corners: jsonEncode(<Object?>[
                      for (final int i in <int>[1, 3, 5, 7, 9, 14, 16])
                        _line[i].sublist(0, 2),
                    ]),
                    sampleDrivingLine: jsonEncode(<String, Object?>{
                      'closed': true,
                      'points': <Object?>[
                        for (final List<double> p in _line)
                          <String, Object?>{
                            'lat': p[0],
                            'lng': p[1],
                            'prev': <String, double>{'lat': p[2], 'lng': p[3]},
                            'next': <String, double>{'lat': p[4], 'lng': p[5]},
                          },
                      ],
                    }),
                  ),
                ],
              ),
            ]),
          ),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              <Object?>[],
              routes: <String, Object?>{
                '$older/segments': <String, Object?>{
                  ...segments,
                  'segments': <Object?>[
                    for (final (int i, int ms) in _sectors(4).indexed)
                      <String, Object?>{
                        'lap_number': 4,
                        'segment_index': i,
                        'duration_ms': ms,
                      },
                  ],
                },
                '/segments': segments,
                '/corners': <String, Object?>{
                  'session_id': sessionId,
                  'corners': <Object?>[],
                },
                '/opportunities': emptyOpportunitiesJson(),
                '/analysis/gg': gg,
              },
            ),
          ),
          keyValueStoreProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: home,
        ),
      );
      Future<void> shoot(String name) async {
        await tester.pumpAndSettle();
        await binding.takeScreenshot('laps_${theme}_$name');
      }

      /// Lets a replay run for [seconds], then holds it there while the map's
      /// tiles arrive.
      Future<void> playFor(int seconds) async {
        await tester.pump();
        await tester.pump(Duration(seconds: seconds));
        await tester.tap(find.byIcon(Icons.pause_rounded));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 2));
      }

      await tester.pumpWidget(
        host(const SessionSummaryScreen(sessionId: sessionId)),
      );
      await tester.pumpAndSettle();
      if (dark) await binding.convertFlutterSurfaceToImage();
      await shoot('01_summary');

      await tester.ensureVisible(find.text('Lap times'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See all').hitTestable().last);
      await shoot('02_lap_times');

      await tester.tap(find.text('Lap 5'));
      await playFor(6);
      await shoot('03_replay_drive');
      await tester.tap(find.text('Line'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await shoot('03b_replay_line');

      await tester.tap(find.text('Compare'));
      await shoot('04_pick_a_lap');
      await tester.tap(find.text('3 Oct 2026'));
      await shoot('05_another_session');
      await tester.tap(find.text('This session'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lap 4'));
      await shoot('06_comparing');
      final Finder compared = find.bySemanticsLabel(
        RegExp('Compared with Lap 4'),
      );
      expect(compared, findsOneWidget);

      await tester.tap(compared);
      await shoot('06b_stop_comparing');
      await tester.tap(find.text('3 Oct 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lap 4').hitTestable().last);
      await shoot('07_comparing_another_day');
      expect(find.textContaining('3 Oct'), findsWidgets);

      await tester.tap(find.text('Graphs'));
      await shoot('08_comparing_graphs');
      await tester.tap(find.text('Drive'));
      await shoot('08b_comparing_drive');
      await tester.tap(find.text('Line'));
      await tester.pumpAndSettle();

      // Three moments of one lap giving way to the next.
      Future<void> chooseLap(String lap) async {
        await tester.tap(find.bySemanticsLabel(RegExp('Choose another lap')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: find.byType(RlSheet), matching: find.text(lap)),
        );
      }

      await chooseLap('Lap 6');
      await tester.pump();
      for (final int ms in <int>[0, 60, 80]) {
        await tester.pump(Duration(milliseconds: ms));
        await binding.takeScreenshot('laps_${theme}_09_stepping_$ms');
      }
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await chooseLap('Lap 8');
      await shoot('10_last_lap');
      expect(find.text('Lap 8'), findsWidgets);

      await tester.pumpWidget(host(const TimeLostScreen(sessionId: sessionId)));
      await tester.pumpAndSettle();
      await shoot('11_time_lost');
      await tester.pumpWidget(host(const TurnsScreen(sessionId: sessionId)));
      await tester.pumpAndSettle();
      await shoot('12_turns');

      await tester.pumpWidget(
        host(
          const ScoreDrilldownScreen(
            sessionId: older,
            score: SessionScore.execution,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await shoot('14_execution_100');

      await tester.pumpWidget(
        host(
          const ScoreDrilldownScreen(
            sessionId: sessionId,
            score: SessionScore.control,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The wheel's data is read after the first frame.
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GgPlot), findsOneWidget);
      await shoot('15_control');
    });
  }
}
