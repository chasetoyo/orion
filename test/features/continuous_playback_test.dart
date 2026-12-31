import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/drive_line.dart';
import 'package:orion/features/sessions/application/lap_analysis.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_lap.dart';
import 'package:orion/features/sessions/application/playback_view_controller.dart';
import 'package:orion/features/sessions/presentation/lap_playback_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_line_painter.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_shape_view.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_drive_view.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_lanes.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/saved_session_seeds.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// Laps of 1.2 km in about 30 s each, out lap first, recorded as one drive.
/// The line falls between two samples, and every lap runs a little wider.
const List<double> _lapS = <double>[30.03, 30.47, 29.96, 30.21];
const double _radiusM = 190;

List<ApiTelemetrySample> _session({double everyS = 0.1, int fixEvery = 1}) {
  final List<ApiTelemetrySample> samples = <ApiTelemetrySample>[];
  double lapStart = 0;
  int lap = 0;
  Map<String, Object?>? held;
  for (int i = 0; ; i++) {
    final double at = i * everyS;
    while (lap < _lapS.length && at >= lapStart + _lapS[lap]) {
      lapStart += _lapS[lap];
      lap++;
    }
    if (lap >= _lapS.length) return samples;
    final double share = (at - lapStart) / _lapS[lap];
    final double turn = share * 2 * math.pi;
    final double wide = _radiusM + (lap + share) * 3;
    final Map<String, Object?> json = sampleJson(
      elapsedS: at,
      lat: 39 + wide * math.sin(turn) / 111195,
      lng: -77 + wide * math.cos(turn) / 111195 / math.cos(39 * math.pi / 180),
      lapNumber: lap,
      speedMph: 90 + 10 * math.cos(turn),
      accelX: 0.3 * math.sin(turn),
      accelY: 1,
      obd: i % 7 == 0
          ? <String, Object?>{'Engine RPM': 6000 + 500 * math.cos(turn)}
          : null,
    );
    final bool fix = i % fixEvery == 0;
    if (fix) held = json;
    json['gps_update'] = fix;
    for (final String key in <String>['lat', 'lng', 'speed_mph']) {
      json[key] = held![key];
    }
    samples.add(ApiTelemetrySample.fromJson(json));
  }
}

Future<FakeSessionStore> _store({int fixEvery = 1}) async {
  final FakeSessionStore store = FakeSessionStore(<StoredSession>[
    storedSession(id: sessionId),
  ]);
  final List<ApiTelemetrySample> samples = _session(fixEvery: fixEvery);
  await store.seedLaps(sessionId, <ApiLap>[
    for (int lap = 0; lap < _lapS.length; lap++)
      ApiLap.fromJson(
        lapJson(
          lapNumber: lap,
          id: 'l$lap',
          durationMs: (_lapS[lap] * 1000).round(),
          quality: lap == 0 ? 'out' : 'clean',
        ),
      ),
  ]);
  for (int lap = 0; lap < _lapS.length; lap++) {
    await store.seedSamples(sessionId, lap, <ApiTelemetrySample>[
      for (final ApiTelemetrySample s in samples)
        if (s.lapNumber == lap) s,
    ]);
  }
  return store;
}

List<StoredSample> _stored({int fixEvery = 1}) => StoredSample.fromColumns(
  sessionId,
  telemetryColumnsJson(_session(fixEvery: fixEvery)),
);

void main() {
  group('two laps driven one after the other', () {
    for (final (String name, int fixEvery) in <(String, int)>[
      ('10 Hz', 1),
      ('1 Hz', 10),
    ]) {
      test('meet at the line, at $name', () {
        final List<StoredSample> session = _stored(fixEvery: fixEvery);
        PlaybackLap lap(int n, [PlaybackLap? first]) => PlaybackLap.of(
          session,
          n,
          duration: Duration(milliseconds: (_lapS[n] * 1000).round()),
          origin: first?.positions.first,
          drivenM: first?.metres.last ?? 0,
        )!;
        final PlaybackLap one = lap(1);
        final PlaybackLap two = lap(2, one);

        expect(one.rollsInto(two), isTrue);
        expect(two.rollsInto(one), isFalse);
        expect(one.elapsedS.first, 0);
        expect(one.elapsedS.last, closeTo(_lapS[1], 1e-6));
        for (final String id in <String>[
          PlaybackChannel.speedId,
          'Engine RPM',
        ]) {
          expect(two.values[id]!.first, closeTo(one.values[id]!.last!, 1e-6));
        }

        // The same road, driven from either side of the line.
        final DriveLap leaving = one.drive!.between(null, two.drive);
        final DriveLap joining = two.drive!.between(one.drive, null);
        final double lengthM = one.metres.last;
        for (double m = -60; m <= 200; m += 5) {
          expect(
            (leaving.line.pointAt(lengthM + m) - joining.line.pointAt(m))
                .distance,
            lessThan(0.05),
            reason: '$m m from the line',
          );
          expect(leaving.phaseAt(lengthM + m), joining.phaseAt(m));
        }
      });
    }

    test('a recording that stopped in between is not joined up', () {
      final List<StoredSample> session = <StoredSample>[
        for (final StoredSample s in _stored())
          if (s.lapNumber != 2 || s.elapsedS > _lapS[0] + _lapS[1] + 8) s,
      ];
      final PlaybackLap one = PlaybackLap.of(session, 1)!;
      final PlaybackLap two = PlaybackLap.of(session, 2)!;
      expect(one.endsRolling, isFalse);
      expect(one.rollsInto(two), isFalse);
    });
  });

  group('playing over the line', () {
    Future<void> open(
      WidgetTester tester,
      PlaybackTab tab, {
      int playedMs = 30000,
    }) async {
      final InMemoryKeyValueStore prefs = InMemoryKeyValueStore();
      await prefs.setString(PlaybackTabController.storageKey, tab.name);
      final FakeSessionStore store = await _store();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sessionStoreProvider.overrideWithValue(store),
            trackStoreProvider.overrideWithValue(FakeTrackStore()),
            httpServiceProvider.overrideWithValue(
              ScriptedHttpService(<Object?>[]),
            ),
            keyValueStoreProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            home: const LapPlaybackScreen(sessionId: sessionId, lapNumber: 1),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      await tester.pump(Duration(milliseconds: playedMs - 15000));
    }

    /// Reads something off every frame from just before the line to just after,
    /// and how many of them were of the lap after.
    Future<(List<T>, int)> frames<T>(
      WidgetTester tester,
      T Function() read,
    ) async {
      final List<T> seen = <T>[];
      int after = 0;
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        seen.add(read());
        if (find.text('Lap 2').evaluate().isNotEmpty) after++;
      }
      return (seen, after);
    }

    testWidgets('the road and the dials do not skip a beat', (
      WidgetTester tester,
    ) async {
      await open(tester, PlaybackTab.drive);
      final (List<(Offset, Offset, double)> seen, int after) = await frames(
        tester,
        () {
          final PlaybackDriveView view = tester.widget<PlaybackDriveView>(
            find.byType(PlaybackDriveView),
          );
          final double atM = view.lap.metresAt(view.seconds);
          return (
            view.lap.line.pointAt(atM),
            view.lap.line.pointAt(atM + 150),
            view.lap.valueAt(PlaybackChannel.speedId, view.seconds)! /
                view.lap.peakOf(PlaybackChannel.speedId),
          );
        },
      );
      expect(after, inInclusiveRange(20, 50));
      // 1.2 km in 30 s is 0.67 m a frame.
      for (int i = 1; i < seen.length; i++) {
        final double moved = (seen[i].$1 - seen[i - 1].$1).distance;
        expect(moved, inInclusiveRange(0.55, 0.8), reason: 'frame $i');
        expect((seen[i].$2 - seen[i - 1].$2).distance, lessThan(1));
        expect((seen[i].$3 - seen[i - 1].$3).abs(), lessThan(0.005));
      }
    });

    testWidgets('the graphs scroll on, following the car', (
      WidgetTester tester,
    ) async {
      await open(tester, PlaybackTab.graphs, playedMs: 29500);
      await tester.tap(find.bySemanticsLabel('Follow the car'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      /// The speed graph's line at three places across it, and what the track
      /// panel is centred on.
      (List<double>, double, Offset) read() {
        final PlaybackLanes lanes = tester.widget<PlaybackLanes>(
          find.byType(PlaybackLanes),
        );
        final double totalS = lanes.elapsedS.last;
        final double nowS = lanes.progress * totalS;
        final (double startS, double endS) = laneWindow(
          totalS,
          nowS,
          lanes.windowS,
          runsFrom: lanes.before != null,
          runsOn: lanes.after != null,
          overrun: lanes.overrun,
        );
        double speedAt(double s) {
          final (PlaybackLap? lap, double fromS) = s < 0
              ? (lanes.before?.lap, -(lanes.before?.lap.elapsedS.last ?? 0))
              : s > totalS
              ? (lanes.after?.lap, totalS)
              : (null, 0);
          final List<double> atS = lap?.elapsedS ?? lanes.elapsedS;
          final List<double?> speeds =
              (lap?.values ?? lanes.values)[PlaybackChannel.speedId]!;
          final (int i, double t) = LapAnalysis.bracketFor(atS, s - fromS);
          return speeds[i]! + (speeds[i + 1]! - speeds[i]!) * t;
        }

        final LapShapeView track = tester.widget<LapShapeView>(
          find.byType(LapShapeView),
        );
        return (
          <double>[
            for (final double share in <double>[0.05, 0.5, 0.95])
              speedAt(startS + (endS - startS) * share),
          ],
          endS - startS,
          track.shape.pointAt(track.atM),
        );
      }

      final (List<(List<double>, double, Offset)> seen, int after) =
          await frames(tester, read);
      expect(after, inInclusiveRange(15, 45));
      final (double, double) range = tester
          .widget<PlaybackLanes>(find.byType(PlaybackLanes))
          .ranges[PlaybackChannel.speedId]!;
      expect(range.$2 - range.$1, closeTo(20, 1));
      for (int i = 1; i < seen.length; i++) {
        expect(seen[i].$2, closeTo(seen[i - 1].$2, 1e-6), reason: 'frame $i');
        for (int at = 0; at < 3; at++) {
          expect(
            (seen[i].$1[at] - seen[i - 1].$1[at]).abs(),
            lessThan(0.1),
            reason: 'frame $i, place $at',
          );
        }
        expect(
          (seen[i].$3 - seen[i - 1].$3).distance,
          inInclusiveRange(0.5, 0.85),
          reason: 'frame $i',
        );
      }
    });

    testWidgets('the followed map glides on', (WidgetTester tester) async {
      await open(tester, PlaybackTab.line);
      LapLinePainter line() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((CustomPaint p) => p.foregroundPainter)
          .whereType<LapLinePainter>()
          .single;
      final (List<Offset> seen, int after) = await frames(tester, () {
        final LapLinePainter p = line();
        int i = 0;
        while (p.relativeElapsedS[i + 1] < p.liveElapsedS) {
          i++;
        }
        return Offset.lerp(
          p.points[i],
          p.points[i + 1],
          (p.liveElapsedS - p.relativeElapsedS[i]) /
              (p.relativeElapsedS[i + 1] - p.relativeElapsedS[i]),
        )!;
      });
      expect(after, inInclusiveRange(20, 50));
      // The map moves under the car, which all but stands still on screen.
      for (int i = 1; i < seen.length; i++) {
        expect(
          (seen[i] - seen[i - 1]).distance,
          lessThan(1.5),
          reason: 'frame $i',
        );
      }
    });
  });
}
