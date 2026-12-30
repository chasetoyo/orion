import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/lap_timer/application/lap_progress.dart';
import 'package:orion/services/database/stored_track.dart';

StoredTrackConfig _config({String? line, String? corners, String? start}) =>
    StoredTrackConfig(
      id: 'c',
      trackId: 't',
      name: 'Club',
      isDefault: true,
      official: true,
      startLine: start ?? '[-0.001,0.002,0.001,0.002]',
      sampleDrivingLine: line,
      corners: corners,
    );

/// A square about 445 m a side, seeded as corners, with the line half way
/// along its north edge.
const String _square = '[[0,0],[0,0.004],[-0.004,0.004],[-0.004,0]]';

GeoPoint _at(double lat, double lng) => GeoPoint(latitude: lat, longitude: lng);

/// Half a lap from the line, with the square drawn west to east.
final List<GeoPoint> _halfLap = <GeoPoint>[
  for (double lng = 0.002; lng <= 0.004; lng += 0.0005) _at(0, lng),
  for (double lat = -0.0005; lat >= -0.004; lat -= 0.0005) _at(lat, 0.004),
  for (double lng = 0.0035; lng >= 0.002; lng -= 0.0005) _at(-0.004, lng),
];

void main() {
  test('nothing to draw without a shape or a line', () {
    expect(LapProgress.forConfig(_config()), isNull);
    expect(
      LapProgress.forConfig(_config(corners: _square, start: '[]')),
      isNull,
    );
  });

  test('half a lap fills half the outline, and a new lap empties it', () {
    final LapProgress progress =
        LapProgress.forConfig(_config(corners: _square))!
          ..place(_halfLap.first)
          ..startLap();
    _halfLap.skip(1).forEach(progress.place);
    expect(progress.shares.travelled, closeTo(0.5, 0.01));

    progress
      ..place(_halfLap.first)
      ..startLap();
    expect(progress.shares.travelled, closeTo(0, 0.01));
  });

  test('corners drawn against the way it is driven fill the other way', () {
    final LapProgress progress =
        LapProgress.forConfig(
            _config(corners: '[[-0.004,0],[-0.004,0.004],[0,0.004],[0,0]]'),
          )!
          ..place(_halfLap.first)
          ..startLap();
    _halfLap.skip(1).forEach(progress.place);
    expect(progress.shares.travelled, closeTo(-0.5, 0.01));
  });

  test('a fix just short of the line does not fill the whole lap', () {
    final LapProgress progress =
        LapProgress.forConfig(_config(corners: _square))!
          ..place(_at(0, 0.0019))
          ..startLap();
    expect(progress.shares.travelled.abs(), lessThan(0.02));
  });

  test('the car leaves the outline when it leaves the track', () {
    final LapProgress progress = LapProgress.forConfig(
      _config(corners: _square),
    )!..place(_at(0.02, 0.02));
    expect(progress.at, isNull);
    progress.place(_at(0, 0.003));
    expect(progress.at, isNotNull);
  });

  test('a straight beside another keeps the car on the one it is on', () {
    // Two straights 33 m apart, joined far away at each end.
    final LapProgress progress =
        LapProgress.forConfig(
            _config(
              corners: '[[0,0],[0,0.02],[-0.0003,0.02],[-0.0003,0]]',
              start: '[-0.0001,0.001,0.0001,0.001]',
            ),
          )!
          ..place(_at(0, 0.001))
          ..startLap();
    for (double lng = 0.0015; lng <= 0.01; lng += 0.0005) {
      // Run wide, so the far straight is the nearer one.
      progress.place(_at(-0.0002, lng));
    }
    expect(progress.shares.travelled, closeTo(0.22, 0.02));
  });
}
