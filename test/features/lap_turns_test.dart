import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/lap_analysis.dart';
import 'package:orion/features/sessions/application/lap_turns.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/database/stored_session.dart';

ApiLapCorner corner(int index, double at, double mph, {double? brake}) =>
    ApiLapCorner(
      id: '$index',
      lapId: 'lap',
      sessionId: 'session',
      cornerIndex: index,
      lapNumber: 1,
      apexDistanceM: at,
      minSpeedMph: mph,
      brakePointM: brake,
    );

void main() {
  /// A sample every ten metres for a kilometre, slowest at 300 and 700.
  final List<double> metres = <double>[for (int i = 0; i <= 100; i++) i * 10.0];
  final List<double?> speeds = <double?>[
    for (int i = 0; i <= 100; i++)
      switch (i) {
        30 => 40,
        70 => 55,
        _ => 90,
      },
  ];

  List<LapTurn> turns() => lapTurns(
    corners: <ApiLapCorner>[
      // Measured along the driving line, so a little out for this lap.
      corner(1, 712, 55),
      corner(0, 292, 40, brake: 84),
    ],
    metres: metres,
    speeds: speeds,
  );

  test('a turn lands on the sample that was slowest, in lap order', () {
    expect(<int>[for (final LapTurn t in turns()) t.number], <int>[1, 2]);
    expect(<int>[for (final LapTurn t in turns()) t.apexIndex], <int>[30, 70]);
    expect(turns().first.brakeIndex, 22);
    expect(turns().last.brakeIndex, isNull);
  });

  test('turns change halfway between, and share out the whole lap', () {
    expect(turnAt(turns(), 0)?.number, 1);
    expect(turnAt(turns(), 499)?.number, 1);
    expect(turnAt(turns(), 501)?.number, 2);
    expect(turnAt(turns(), 1000)?.number, 2);
    expect(turnAt(const <LapTurn>[], 10), isNull);
  });

  test('a corner with no distance is left out rather than guessed', () {
    expect(
      lapTurns(
        corners: const <ApiLapCorner>[
          ApiLapCorner(
            id: 'x',
            lapId: 'lap',
            sessionId: 'session',
            cornerIndex: 0,
            lapNumber: 1,
            minSpeedMph: 40,
          ),
        ],
        metres: metres,
        speeds: speeds,
      ),
      isEmpty,
    );
  });

  List<StoredSample> braking(List<double> g) => <StoredSample>[
    for (int i = 0; i < g.length; i++)
      StoredSample(
        id: '$i',
        sessionId: 'session',
        elapsedS: i / 10,
        lat: 39,
        lng: -77,
        accelX: g[i],
      ),
  ];

  test('phases read the smoothed longitudinal G', () {
    final List<DrivePhase>? phases = drivePhases(
      braking(<double>[
        for (int i = 0; i < 10; i++) -0.6,
        for (int i = 0; i < 10; i++) 0,
        for (int i = 0; i < 10; i++) 0.3,
      ]),
    );
    expect(phases?[4], DrivePhase.braking);
    expect(phases?[15], DrivePhase.steady);
    expect(phases?[27], DrivePhase.accelerating);
    expect(drivePhases(braking(<double>[0, 0, 0])), isNull);
  });

  test('the map moves evenly over a line that does not', () {
    // One-second fixes, each a metre or two off the road.
    final List<GeoPoint> jagged = <GeoPoint>[
      for (int i = 0; i <= 40; i++)
        GeoPoint(
          latitude: 39 + i * 20 / 111195,
          longitude: -77 + (i.isEven ? 1.5 : -1.5) / 86400,
        ),
    ];
    final List<double> along = <double>[for (int i = 0; i <= 40; i++) i * 20.0];
    double widest = 0;
    for (double at = 200; at < 600; at++) {
      final GeoPoint p = followPoint(jagged, along, at, closed: true);
      final double off = (p.longitude + 77).abs() * 86400;
      if (off > widest) widest = off;
    }
    expect(widest, lessThan(0.3));
  });

  test('bracketFor finds the first moment reached', () {
    expect(LapAnalysis.bracketFor(<double>[0, 1, 1, 2, 4], 1), (0, 1.0));
    expect(LapAnalysis.bracketFor(<double>[0, 1, 1, 2, 4], 3), (3, 0.5));
    expect(LapAnalysis.bracketFor(<double>[0, 1, 1, 2, 4], 9), (3, 1.0));
  });
}
