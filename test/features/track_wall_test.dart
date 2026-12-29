import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/ghost_lap.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/track_wall.dart';
import 'package:orion/features/sessions/presentation/widgets/track_wall_view.dart';
import 'package:orion/services/database/stored_session.dart';

void main() {
  const PlaybackChannel speed = PlaybackChannel(
    id: PlaybackChannel.speedId,
    label: 'Speed',
    unit: 'mph',
    isBuiltIn: true,
  );
  final PlaybackChannel lateral = PlaybackChannel.builtIns.firstWhere(
    (PlaybackChannel c) => c.id == PlaybackChannel.lateralGId,
  );

  /// A kilometre north, a sample every ten metres.
  final List<double> metres = <double>[for (int i = 0; i <= 100; i++) i * 10];
  final List<GeoPoint> north = <GeoPoint>[
    for (final double m in metres)
      GeoPoint(latitude: 39 + m / 111195, longitude: -77),
  ];
  final WallPath path = WallPath.from(north, metres)!;
  int post(double atM) => path.bracket(atM).$1;

  test('posts are evenly spaced, with north up', () {
    expect(path.posts, hasLength(WallPath.steps + 1));
    expect(path.posts.first, Offset.zero);
    expect(path.posts.last.dy, closeTo(-1000, 1));
    // The long way is laid across the screen.
    expect(math.cos(path.broadside).abs(), lessThan(0.01));
    expect(WallPath.from(north.take(1).toList(), <double>[0]), isNull);
  });

  test('a channel stands tallest where it read highest', () {
    final TrackWall wall = TrackWall.ofChannel(
      speed,
      <double?>[for (int i = 0; i <= 100; i++) i < 50 ? 40.0 + i : 140.0 - i],
      path: path,
      metres: metres,
    );
    expect(wall.low, 40);
    expect(wall.high, 90);
    expect(wall.posts[post(500)].height, greaterThan(0.95));
    // Never flat on the ground, so the slow end is still a wall.
    expect(wall.posts.first.height, inExclusiveRange(0, 0.2));
  });

  test('cornering counts the same to either side', () {
    final TrackWall wall = TrackWall.ofChannel(
      lateral,
      <double?>[for (int i = 0; i <= 100; i++) i < 50 ? -1 : 1],
      path: path,
      metres: metres,
    );
    expect(wall.posts[10].height, wall.posts[170].height);
    expect(wall.low, 0);
  });

  test('a missing reading leaves a hole, and none at all draws nothing', () {
    final TrackWall wall = TrackWall.ofChannel(
      speed,
      <double?>[for (int i = 0; i <= 100; i++) i > 40 && i < 60 ? null : 50],
      path: path,
      metres: metres,
    );
    expect(wall.posts[post(500)].tone, isNull);
    expect(wall.posts[post(100)].tone, isNotNull);
    expect(
      TrackWall.ofChannel(
        speed,
        List<double?>.filled(101, null),
        path: path,
        metres: metres,
      ).posts.every((WallPost p) => p.tone == null),
      isTrue,
    );
  });

  test('the gap wall points at where the time went', () {
    // The other lap runs level, but for losing a second between 400 and 600 m.
    List<double> times({required bool slow}) => <double>[
      for (final double m in metres)
        m / 25 + (slow ? ((m - 400) / 200).clamp(0, 1) : 0),
    ];
    final GhostLap ghost = GhostLap.from(<StoredSample>[
      for (int i = 0; i <= 100; i++)
        StoredSample(
          id: '$i',
          sessionId: 's',
          elapsedS: times(slow: false)[i],
          lat: north[i].latitude,
          lng: north[i].longitude,
        ),
    ])!;
    TrackWall wallOf({required bool slow}) => TrackWall.ofGap(
      ghost,
      path: path,
      metres: metres,
      elapsedS: times(slow: slow),
    );
    final TrackWall lost = wallOf(slow: true);
    expect(lost.posts[post(500)].height, greaterThan(0.95));
    expect(lost.posts[post(500)].tone, 1);
    expect(lost.posts[post(100)].height, lessThan(0.05));
    // Two level laps are not blown up into hills.
    expect(
      wallOf(slow: false).posts.every((WallPost p) => p.height < 0.05),
      isTrue,
    );

    final LapComparison comparison = LapComparison.of(
      ghost,
      elapsedS: times(slow: true),
      metres: metres,
    );
    expect(comparison.gapMs.last, closeTo(1000, 1));
    expect(comparison.losing[50], isTrue);
  });

  test('the track stays on the panel however it is turned', () {
    const Size panel = Size(390, 240);
    for (double yaw = 0; yaw < 6.3; yaw += 0.3) {
      final WallCamera camera = WallCamera.fit(
        path.posts,
        yaw: yaw,
        size: panel,
      );
      for (final Offset p in path.posts) {
        final Offset at = camera.toScreen(p);
        expect((Offset.zero & panel).contains(at), isTrue);
        expect(at.dy - camera.wallHeight, greaterThanOrEqualTo(0));
      }
    }
  });
}
