import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/services/database/stored_session.dart';

StoredSample sampleAt(
  double elapsedS, {
  Map<String, double>? obd,
  double speedMph = 80,
  double accelY = 0.5,
  double accelZ = 1,
  bool gpsUpdate = false,
}) {
  return StoredSample(
    id: 'sample-$elapsedS',
    sessionId: 'session-1',
    elapsedS: elapsedS,
    lat: 39.235,
    lng: -77.968,
    speedMph: speedMph,
    accelY: accelY,
    accelZ: accelZ,
    obd: obd,
    gpsUpdate: gpsUpdate,
  );
}

void main() {
  test('a logger\'s underscores are not shown', () {
    String title(String id) => PlaybackChannel.engine(id).title;
    expect(title('Throttle_Pedal'), 'Throttle pedal');
    expect(title('ENGINE_RPM'), 'ENGINE RPM');
    expect(title('oil_Temp_(C)'), 'Oil temp (C)');
    // Already words, so left as the driver knows it.
    expect(title('Engine RPM'), 'Engine RPM');
  });

  test('a unit at the end of a name moves beside the figure', () {
    (String, String) read(String id) {
      final PlaybackChannel channel = PlaybackChannel.engine(id);
      return (channel.name, channel.unitFor(UnitSystem.imperial));
    }

    expect(read('Coolant Temp (C)'), ('Coolant Temp', '°C'));
    expect(read('Engine coolant temperature (℉)'), (
      'Engine coolant temperature',
      '°F',
    ));
    expect(read('Engine Speed (RPM)'), ('Engine Speed', 'rpm'));
    expect(read('Throttle (%)'), ('Throttle', '%'));
    // Not a unit, so it stays part of the name.
    expect(read('Power (from Torque and RPM)'), (
      'Power (from Torque and RPM)',
      '',
    ));
    expect(read('Power (from Torque and RPM) (hp)'), (
      'Power (from Torque and RPM)',
      'hp',
    ));
  });

  group('fillObdForward', () {
    test('carries a reading forward into the samples that follow', () {
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Engine RPM': 3200}),
        sampleAt(0.04),
        sampleAt(0.08),
      ]);

      expect(filled[0]['Engine RPM'], 3200);
      expect(filled[1]['Engine RPM'], 3200);
      expect(filled[2]['Engine RPM'], 3200);
    });

    test('never invents a value between two readings', () {
      // The whole reason the fill is forward-only: an engine channel is a step
      // function sampled slowly, and a smooth ramp between 3200 and 5400 would
      // draw a curve the car never reported.
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Engine RPM': 3200}),
        sampleAt(0.04),
        sampleAt(0.08),
        sampleAt(0.12, obd: <String, double>{'Engine RPM': 5400}),
      ]);

      expect(filled.map((Map<String, double> m) => m['Engine RPM']), <double>[
        3200,
        3200,
        3200,
        5400,
      ]);
    });

    test('leaves samples before the first reading absent', () {
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0),
        sampleAt(0.04),
        sampleAt(0.08, obd: <String, double>{'Engine RPM': 3200}),
      ]);

      // Nothing was known yet — a zero here would be a reading the car never
      // gave, and zero RPM is a real value.
      expect(filled[0].containsKey('Engine RPM'), isFalse);
      expect(filled[1].containsKey('Engine RPM'), isFalse);
      expect(filled[2]['Engine RPM'], 3200);
    });

    test('carries each channel independently', () {
      // Channels answer at their own rates, so a fresh RPM must not blank out
      // a coolant reading that simply was not due.
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Engine RPM': 3200, 'Coolant': 90}),
        sampleAt(0.04, obd: <String, double>{'Engine RPM': 3400}),
      ]);

      expect(filled[1]['Engine RPM'], 3400);
      expect(filled[1]['Coolant'], 90);
    });

    test('a lap with no engine data yields empty maps, not nulls', () {
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0),
        sampleAt(0.04),
      ]);

      expect(filled, hasLength(2));
      expect(filled.every((Map<String, double> m) => m.isEmpty), isTrue);
    });

    test('each entry is a snapshot, not a view of one mutating map', () {
      final List<Map<String, double>> filled = fillObdForward(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Engine RPM': 3200}),
        sampleAt(0.04, obd: <String, double>{'Engine RPM': 5400}),
      ]);

      // A shared map would make every sample read as the last value, which is
      // the sort of bug a graph hides by looking plausible.
      expect(filled[0]['Engine RPM'], 3200);
      expect(filled[1]['Engine RPM'], 5400);
    });
  });

  group('channelsForLap', () {
    test('offers the built-ins for a lap with no engine data', () {
      final List<PlaybackChannel> channels = channelsForLap(<StoredSample>[
        sampleAt(0),
        sampleAt(0.04, accelZ: 1.1),
      ]);

      // A lap driven without an adapter still has something worth plotting.
      expect(channels, PlaybackChannel.builtIns);
    });

    test('leaves out vertical G when nothing measured it', () {
      // Phone GPS has no accelerometer, so every sample carries the default.
      final List<PlaybackChannel> channels = channelsForLap(<StoredSample>[
        sampleAt(0),
        sampleAt(0.04),
      ]);

      expect(
        channels.map((PlaybackChannel c) => c.id),
        isNot(contains(PlaybackChannel.verticalGId)),
      );
      expect(
        PlaybackPreset.all
            .firstWhere(
              (PlaybackPreset p) => p.id == PlaybackPreset.elevationId,
            )
            .resolve(channels)
            .map((PlaybackChannel c) => c.id),
        <String>[PlaybackChannel.speedId, PlaybackChannel.altitudeId],
      );
    });

    test('adds the union of engine channels the lap actually captured', () {
      final List<PlaybackChannel> channels = channelsForLap(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Engine RPM': 3200}),
        sampleAt(0.04, obd: <String, double>{'Throttle (%)': 40}),
      ]);

      final List<String> engine = <String>[
        for (final PlaybackChannel c in channels)
          if (!c.isBuiltIn) c.id,
      ];
      // Sorted, so the same lap always offers the same order.
      expect(engine, <String>['Engine RPM', 'Throttle (%)']);
    });

    test('offers what the lap captured, not what is configured now', () {
      // A lap recorded last season should not gain a channel because the
      // adapter's settings changed since, nor lose one it really logged.
      final List<PlaybackChannel> channels = channelsForLap(<StoredSample>[
        sampleAt(0, obd: <String, double>{'Boost (psi)': 9}),
      ]);

      expect(
        channels.any((PlaybackChannel c) => c.id == 'Boost (psi)'),
        isTrue,
      );
      expect(
        channels.any((PlaybackChannel c) => c.id == 'Engine RPM'),
        isFalse,
      );
    });
  });

  group('seriesFor', () {
    test('speed runs straight between GPS fixes instead of stepping', () {
      final List<double?> series =
          seriesFor(PlaybackChannel.builtIns.first, <StoredSample>[
            sampleAt(0, speedMph: 60, gpsUpdate: true),
            sampleAt(0.25, speedMph: 60),
            sampleAt(0.5, speedMph: 60),
            sampleAt(1, speedMph: 70, gpsUpdate: true),
            sampleAt(1.5, speedMph: 70),
          ], const <Map<String, double>>[]);
      expect(series, <double>[60, 62.5, 65, 70, 70]);
    });

    test('a lap with no fixes flagged plots as recorded', () {
      final List<double?> series = seriesFor(
        PlaybackChannel.builtIns.first,
        <StoredSample>[sampleAt(0, speedMph: 60), sampleAt(1, speedMph: 70)],
        const <Map<String, double>>[],
      );
      expect(series, <double>[60, 70]);
    });

    final List<StoredSample> samples = <StoredSample>[
      sampleAt(0, speedMph: 60, obd: <String, double>{'Engine RPM': 3200}),
      sampleAt(0.04, speedMph: 65),
      sampleAt(0.08, speedMph: 70, obd: <String, double>{'Engine RPM': 5400}),
    ];

    test('a built-in reads straight off the sample', () {
      expect(
        seriesFor(PlaybackChannel.builtIns.first, samples, const []),
        <double>[60, 65, 70],
      );
    });

    test('an engine channel reads the forward-filled values', () {
      final List<double?> series = seriesFor(
        const PlaybackChannel(
          id: 'Engine RPM',
          label: 'Engine RPM',
          unit: '',
          isBuiltIn: false,
        ),
        samples,
        fillObdForward(samples),
      );

      expect(series, <double>[3200, 3200, 5400]);
    });

    test('an engine channel with no data at all is all nulls', () {
      final List<double?> series = seriesFor(
        const PlaybackChannel(
          id: 'Nothing',
          label: 'Nothing',
          unit: '',
          isBuiltIn: false,
        ),
        samples,
        fillObdForward(samples),
      );

      expect(series, everyElement(isNull));
    });
  });

  group('display units', () {
    final PlaybackChannel speed = PlaybackChannel.builtIns.firstWhere(
      (PlaybackChannel c) => c.id == PlaybackChannel.speedId,
    );
    final PlaybackChannel altitude = PlaybackChannel.builtIns.firstWhere(
      (PlaybackChannel c) => c.id == PlaybackChannel.altitudeId,
    );

    test('speed is stored in mph and shown per system', () {
      expect(speed.displayValue(100, UnitSystem.imperial), 100);
      expect(speed.displayValue(100, UnitSystem.metric), closeTo(160.9, 0.1));
      expect(speed.unitFor(UnitSystem.imperial), 'mph');
      expect(speed.unitFor(UnitSystem.metric), 'km/h');
    });

    test('altitude is stored in metres and shown per system', () {
      expect(altitude.displayValue(100, UnitSystem.metric), 100);
      expect(
        altitude.displayValue(100, UnitSystem.imperial),
        closeTo(328, 0.1),
      );
      expect(altitude.unitFor(UnitSystem.imperial), 'ft');
      expect(altitude.unitFor(UnitSystem.metric), 'm');
    });

    test('the power preset plots engine power when it was recorded', () {
      final List<PlaybackChannel> plotted = PlaybackPreset.all
          .firstWhere((PlaybackPreset p) => p.id == PlaybackPreset.powerId)
          .resolve(const <PlaybackChannel>[
            PlaybackChannel.engine('Engine Load (%)'),
            PlaybackChannel.engine('Engine Power (hp)'),
            PlaybackChannel.engine('Engine RPM'),
            PlaybackChannel.engine('Throttle (%)'),
          ]);
      expect(plotted.last, const PlaybackChannel.engine('Engine Power (hp)'));
    });

    test('a preset plots the throttle over the accelerator pedal', () {
      final List<PlaybackChannel> plotted = PlaybackPreset.all
          .firstWhere((PlaybackPreset p) => p.id == PlaybackPreset.powerId)
          .resolve(const <PlaybackChannel>[
            PlaybackChannel.engine('Accelerator Pedal (%)'),
            PlaybackChannel.engine('Engine RPM'),
            PlaybackChannel.engine('Throttle (%)'),
          ]);
      expect(plotted, const <PlaybackChannel>[
        PlaybackChannel.engine('Engine RPM'),
        PlaybackChannel.engine('Throttle (%)'),
      ]);
    });

    test('other channels pass through', () {
      const PlaybackChannel engine = PlaybackChannel.engine('RPM');
      expect(engine.displayValue(3000, UnitSystem.metric), 3000);
      expect(engine.unitFor(UnitSystem.imperial), '');
      expect(
        const PlaybackChannel.engine(
          'Throttle (%)',
        ).unitFor(UnitSystem.imperial),
        '%',
      );
    });
  });
}
