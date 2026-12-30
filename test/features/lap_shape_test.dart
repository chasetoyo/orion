import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/application/ghost_lap.dart';
import 'package:orion/features/sessions/application/lap_shape.dart';
import 'package:orion/features/sessions/application/lap_turns.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_shape_view.dart';
import 'package:orion/services/database/stored_session.dart';

void main() {
  /// A kilometre north, a sample every ten metres.
  final List<double> metres = <double>[for (int i = 0; i <= 100; i++) i * 10];
  final List<GeoPoint> north = <GeoPoint>[
    for (final double m in metres)
      GeoPoint(latitude: 39 + m / 111195, longitude: -77),
  ];
  final LapShape shape = LapShape.from(north, metres)!;
  int post(double atM) => shape.bracket(atM).$1;

  test('posts are evenly spaced, with north up', () {
    expect(shape.posts, hasLength(LapShape.steps + 1));
    expect(shape.posts.first, Offset.zero);
    expect(shape.posts.last.dy, closeTo(-1000, 1));
    expect(LapShape.from(north.take(1).toList(), <double>[0]), isNull);
  });

  test('braking and acceleration are read off the nearest sample', () {
    final List<LapTone> tones = phaseTones(
      <DrivePhase>[
        for (int i = 0; i <= 100; i++)
          i < 50 ? DrivePhase.braking : DrivePhase.accelerating,
      ],
      shape: shape,
      metres: metres,
    );
    expect(tones[post(200)], LapTone.braking);
    expect(tones[post(800)], LapTone.accelerating);
    expect(
      phaseTones(null, shape: shape, metres: metres),
      everyElement(LapTone.plain),
    );
  });

  test('the line is coloured where the time went', () {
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
    List<LapTone> tonesOf({required bool slow}) => gapTones(
      ghost,
      shape: shape,
      metres: metres,
      elapsedS: times(slow: slow),
    );
    final List<LapTone> lost = tonesOf(slow: true);
    expect(lost[post(500)], LapTone.lost);
    expect(lost[post(100)], LapTone.even);
    // Two level laps are not blown up into losses.
    expect(tonesOf(slow: false), everyElement(LapTone.even));

    final LapComparison comparison = LapComparison.of(
      ghost,
      elapsedS: times(slow: true),
      metres: metres,
    );
    expect(comparison.gapMs.last, closeTo(1000, 1));
    expect(comparison.losing[50], isTrue);
  });

  test('the lap fills the panel, on its side only when it is tall', () {
    const Size panel = Size(390, 200);
    final LapFit tall = LapFit.of(shape.posts, size: panel, mayTurn: true);
    expect(tall.onSide, isTrue);
    expect(LapFit.of(shape.posts, size: panel).onSide, isFalse);
    final List<Offset> square = <Offset>[
      Offset.zero,
      const Offset(500, 0),
      const Offset(500, 500),
    ];
    expect(LapFit.of(square, size: panel, mayTurn: true).onSide, isFalse);
    for (final Offset p in shape.posts) {
      expect((Offset.zero & panel).contains(tall.toScreen(p)), isTrue);
    }
  });
}
