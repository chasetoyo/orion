import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/core/units/position_fix.dart';
import 'package:orion/features/lap_timer/application/drive_trail.dart';

PositionFix _fix(double lng, {double? mph = 60, double accuracy = 4}) =>
    PositionFix(
      position: GeoPoint(latitude: 0, longitude: lng),
      timestamp: DateTime.utc(2026),
      speedMph: mph,
      accuracyM: accuracy,
    );

void main() {
  test('adds up the way driven, however often the receiver reports', () {
    final DriveTrail trail = DriveTrail();
    // A metre at a time for about a kilometre.
    for (int i = 0; i <= 1000; i++) {
      trail.add(_fix(i * 0.000009));
    }
    expect(trail.distance.metres, closeTo(1000, 10));
    expect(trail.points.length, lessThan(130));
  });

  test('a parked car goes nowhere', () {
    final DriveTrail trail = DriveTrail()..add(_fix(0));
    for (int i = 0; i < 100; i++) {
      trail.add(_fix(i.isEven ? 0.0002 : 0, mph: 0.4));
    }
    expect(trail.distance.metres, 0);
  });

  test('a fix that could be anywhere is left out', () {
    final DriveTrail trail = DriveTrail()
      ..add(_fix(0))
      ..add(_fix(0.01, accuracy: 400));
    expect(trail.points, hasLength(1));
  });
}
