import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/features/sessions/application/summary_providers.dart';
import 'package:orion/features/sessions/presentation/summary/laps_card.dart';
import 'package:orion/services/database/stored_session.dart';

void main() {
  Future<TopSpeedSpot?> spotFor(double serverMph) async {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        sessionByIdProvider('s').overrideWith(
          (_) async => StoredSession(
            id: 's',
            userId: 'u',
            summary: StoredSessionSummary(topSpeedMph: serverMph),
          ),
        ),
        sessionTelemetryProvider('s').overrideWith(
          (_) => Stream<List<StoredSample>>.value(<StoredSample>[
            for (final (int i, double mph) in <double>[80, 120.2, 95].indexed)
              StoredSample(
                id: '$i',
                sessionId: 's',
                elapsedS: i.toDouble(),
                lat: 39 + i / 100,
                lng: -77,
                lapNumber: i,
                speedMph: mph,
              ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(topSpeedSpotProvider('s'), (_, _) {});
    await container.read(sessionByIdProvider('s').future);
    await container.read(sessionTelemetryProvider('s').future);
    await container.pump();
    return container.read(topSpeedSpotProvider('s'));
  }

  test('top speed is placed at the fastest sample', () async {
    final TopSpeedSpot? spot = await spotFor(120);
    expect(spot?.lapNumber, 1);
    expect(spot?.position.latitude, closeTo(39.01, 1e-9));
  });

  test(
    'a fastest sample that is not the server figure places nothing',
    () async {
      expect(await spotFor(112), isNull);
    },
  );

  test('gridlines land on round times and stay few', () {
    expect(LapTimeChartPainter.gridTimes(127960, 133500), <int>[
      128000,
      130000,
      132000,
    ]);
    expect(
      LapTimeChartPainter.gridTimes(60000, 60000 + 7200000).length,
      lessThan(6),
    );
    expect(LapTimeChartPainter.gridTimes(45210, 45310), hasLength(1));
  });
}
