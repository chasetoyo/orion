import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/shared_route.dart';
import 'package:orion/services/api/models/session_analysis.dart';

void main() {
  // A thousandth of a degree of latitude is about 111 m.
  ApiSessionTrace trace(List<double> thousandths) => ApiSessionTrace(
    sessionId: 's',
    channel: null,
    min: 0,
    max: 0,
    points: <ApiTracePoint>[
      for (int i = 0; i < thousandths.length; i++)
        ApiTracePoint(position: _at(thousandths[i]), elapsedS: i * 2, value: 0),
    ],
  );

  test('leaves off everything within 500 m of either end', () {
    final SharedRoute route = SharedRoute.from(
      trace(<double>[0, 2, 4, 6, 10, 14, 18, 20]),
    )!;

    // 4 is 445 m from the start; 18 is 222 m from the end.
    expect(route.positions, <GeoPoint>[_at(6), _at(10), _at(14)]);
    expect(route.elapsedS, <double>[6, 8, 10]);
  });

  test('a pass back by the start is cut too, and the line breaks there', () {
    final SharedRoute route = SharedRoute.from(
      trace(<double>[0, 8, 12, 1, 9, 13, 30]),
    )!;

    expect(route.positions, <GeoPoint>[_at(8), _at(12), _at(9), _at(13)]);
    expect(
      route.elapsedS[2] - route.elapsedS[1],
      greaterThan(route.maxGapS),
      reason: 'a chord across the cut would point at what was hidden',
    );
    expect(route.elapsedS[1] - route.elapsedS[0], lessThan(route.maxGapS));
  });

  test('a drive that never leaves its ends has no route to show', () {
    expect(SharedRoute.from(trace(<double>[0, 2, 4, 2, 0])), isNull);
    expect(SharedRoute.from(trace(<double>[])), isNull);
  });
}

GeoPoint _at(double thousandths) =>
    GeoPoint(latitude: 39 + thousandths / 1000, longitude: -77);
