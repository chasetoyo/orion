import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/drive_line.dart';
import 'package:orion/features/sessions/application/lap_motion.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_scene.dart';
import 'package:orion/services/database/stored_session.dart';

const double _metresPerDegree = 111195;
const GeoPoint _origin = GeoPoint(latitude: 0, longitude: 0);

/// A lap through [places], in metres east and north, a second apart.
DriveLap _lap(
  List<Offset> places, {
  Map<String, List<double?>> values = const <String, List<double?>>{},
}) => DriveLap.from(motion: _motion(places), values: values, origin: _origin)!;

LapMotion _motion(List<Offset> places) => LapMotion.of(<StoredSample>[
  for (int i = 0; i < places.length; i++)
    StoredSample(
      id: '$i',
      sessionId: 's',
      elapsedS: i.toDouble(),
      lat: places[i].dy / _metresPerDegree,
      lng: places[i].dx / _metresPerDegree,
      gpsUpdate: true,
    ),
]);

/// Once round a circle of [radius], a fix every [step] of it.
List<Offset> _circle(double radius, int steps) => <Offset>[
  for (int i = 0; i <= steps; i++)
    Offset(
      radius * math.cos(2 * math.pi * i / steps),
      radius * math.sin(2 * math.pi * i / steps),
    ),
];

void main() {
  final DriveLap north = _lap(<Offset>[
    for (int i = 0; i <= 10; i++) Offset(0, i * 40),
  ]);

  test('a lap that went nowhere has no line', () {
    expect(
      DriveLap.from(
        motion: _motion(const <Offset>[Offset.zero, Offset.zero]),
        values: const <String, List<double?>>{},
        origin: _origin,
      ),
      isNull,
    );
  });

  test('north is up the screen, and the line stops at its ends', () {
    final DriveLine line = north.line;
    expect(line.joins, isFalse);
    expect(line.headingAt(200).dy, closeTo(-1, 0.001));
    expect(line.pointAt(200).dy, closeTo(-200, 1));
    expect(line.pointAt(900), line.points.last);
    expect(line.headingAt(400).dy, closeTo(-1, 0.001));
  });

  test('a lap that ends where it began runs on past the line', () {
    final DriveLine line = _lap(_circle(150, 60)).line;
    expect(line.joins, isTrue);
    expect(
      (line.pointAt(line.lengthM + 50) - line.pointAt(50)).distance,
      lessThan(0.01),
    );
    // Nothing kinks across the line itself.
    final Offset before = line.headingAt(-6);
    final Offset after = line.headingAt(6);
    expect((before - after).distance, lessThan(0.2));
  });

  test('a fix a second still makes a smooth road that keeps its shape', () {
    // Forty metres between fixes: sixteen corners round the circle.
    final DriveLine line = _lap(_circle(100, 16)).line;
    double sharpest = 0;
    for (double m = 0; m < line.lengthM; m += 5) {
      sharpest = math.max(
        sharpest,
        (line.headingAt(m + 5) - line.headingAt(m)).distance,
      );
      expect(line.pointAt(m).distance, closeTo(100, 10));
    }
    // An even curve turns 0.05 in five metres; an unrounded corner, 0.39.
    expect(sharpest, lessThan(0.12));
  });

  test('G reads right and forward, and is left out when there is none', () {
    Map<String, List<double?>> g(double right, double forward) =>
        <String, List<double?>>{
          PlaybackChannel.lateralGId: List<double?>.filled(11, right),
          PlaybackChannel.longitudinalGId: List<double?>.filled(11, forward),
        };
    final List<Offset> road = <Offset>[
      for (int i = 0; i <= 10; i++) Offset(0, i * 40),
    ];
    final Offset load = _lap(road, values: g(0.8, -0.5)).loadAt(4.5)!;
    expect(load.dx, closeTo(0.8, 0.001));
    expect(load.dy, closeTo(-0.5, 0.001));
    expect(_lap(road, values: g(0, 0)).loads, isNull);
    expect(north.loads, isNull);
  });

  test('a reading crosses a hole on the nearer side', () {
    final DriveLap lap = _lap(
      <Offset>[Offset.zero, const Offset(0, 40), const Offset(0, 80)],
      values: <String, List<double?>>{
        'speed': <double?>[40, null, 80],
      },
    );
    expect(lap.valueAt('speed', 0.4), 40);
    expect(lap.valueAt('speed', 1.8), 80);
    expect(lap.valueAt('rpm', 1), isNull);
  });

  test('the camera sits behind the car, looking the way it goes', () {
    const Size size = Size(400, 300);
    final DriveCamera camera = DriveCamera.behind(north.line, 200, size: size);
    final Offset car = camera.toScreen(north.line.pointAt(200));
    final Offset ahead = camera.toScreen(north.line.pointAt(300));
    expect(car.dx, closeTo(200, 1));
    expect(car.dy, inInclusiveRange(150, 300));
    expect(ahead.dy, lessThan(car.dy));
    // East is to the right when heading north.
    expect(
      camera.toScreen(north.line.pointAt(220) + const Offset(5, 0)).dx,
      greaterThan(200),
    );
    expect(
      camera.depthOf(north.line.pointAt(150)),
      lessThan(DriveCamera.nearM),
    );
  });

  test('the car stays above the dials, on a tall phone and a short one', () {
    for (final (Size size, double covered) in <(Size, double)>[
      (const Size(402, 516), 164),
      (const Size(375, 382), 126),
      (const Size(360, 260), 112),
    ]) {
      final DriveCamera camera = DriveCamera.behind(
        north.line,
        200,
        size: size,
        coveredBelow: covered,
      );
      final double back = camera.toScreen(north.line.pointAt(198)).dy;
      expect(back, lessThan(size.height - covered), reason: '$size');
      // With road to see ahead of it.
      expect(
        back - camera.toScreen(north.line.pointAt(300)).dy,
        greaterThan(50),
        reason: '$size',
      );
    }
  });
}
