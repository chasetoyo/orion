import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/racerender_csv.dart';
import 'package:orion/services/api/models/api_session.dart';

ApiTelemetrySample _sample({
  required double elapsedS,
  int? lapNumber,
  bool gpsUpdate = false,
  double gpsDelaySeconds = 0,
  double accuracyM = 2.5,
  double lat = 39.73556,
  double lng = -103.8917433,
  double altitudeM = 1530,
  double speedMph = 10.4,
  double heading = 210.8,
  double accelX = 0.05,
  double accelY = -0.04,
  double accelZ = -0.03,
  bool obdUpdate = false,
  Map<String, Object?> obd = const <String, Object?>{},
}) {
  return ApiTelemetrySample(
    id: 'sample-$elapsedS',
    sessionId: 'session-1',
    elapsedS: elapsedS,
    lapNumber: lapNumber,
    gpsUpdate: gpsUpdate,
    gpsDelaySeconds: gpsDelaySeconds,
    accuracyM: accuracyM,
    lat: lat,
    lng: lng,
    altitudeM: altitudeM,
    speedMph: speedMph,
    heading: heading,
    accelX: accelX,
    accelY: accelY,
    accelZ: accelZ,
    obdUpdate: obdUpdate,
    obd: obd,
  );
}

ApiLap _lap(int number, {int? durationMs}) => ApiLap(
  id: 'lap-$number',
  sessionId: 'session-1',
  lapNumber: number,
  durationMs: durationMs,
);

List<String> _lines(String csv) =>
    csv.split('\n').where((String line) => line.isNotEmpty).toList();

void main() {
  group('header', () {
    test('opens with the magic line, without which features are ignored', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[_sample(elapsedS: 0.21)],
      );
      expect(_lines(csv).first, '# RaceRender Data');
    });

    test('writes the columns in the order RaceRender publishes', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[_sample(elapsedS: 0.21)],
      );
      expect(
        _lines(csv)[1],
        'Time,Lap,GPS_Update,GPS_Delay,Accuracy (m),Latitude,Longitude,'
        'Altitude (m),Speed (MPH),Heading,X,Y,Z',
      );
    });

    test('omits OBD columns entirely when no sample carries any', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[_sample(elapsedS: 0.21)],
      );
      expect(csv, isNot(contains('OBD_Update')));
      expect(csv, isNot(contains('*OBD')));
    });
  });

  group('rows', () {
    test('maps every field to its column', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(
            elapsedS: 0.21,
            lapNumber: 1,
            gpsUpdate: true,
            gpsDelaySeconds: 0.03,
            accuracyM: 3.25,
            lat: 39.1234567,
            lng: -103.7654321,
            altitudeM: 1531.5,
            speedMph: 10.42,
            heading: 211.4,
            accelX: 0.125,
            accelY: -0.25,
            accelZ: 0.375,
          ),
        ],
      );

      expect(
        _lines(csv).last,
        '0.210,1,1,0.03,3.25,39.1234567,-103.7654321,1531.50,10.42,211.4,'
        '0.125,-0.250,0.375',
      );
    });

    test('sorts rows chronologically regardless of input order', () {
      // The spec requires chronological rows, and the exporter must not depend
      // on whatever order the endpoint happened to page them back in.
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 2.0),
          _sample(elapsedS: 0.5),
          _sample(elapsedS: 1.0),
        ],
      );

      final List<String> times = _lines(
        csv,
      ).skip(2).map((String line) => line.split(',').first).toList();
      expect(times, <String>['0.500', '1.000', '2.000']);
    });

    test('leaves Lap empty rather than defaulting an unknown lap to zero', () {
      // Lap 0 is the out-lap — a real value — so it cannot double as the
      // filler for "no lap recorded".
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[_sample(elapsedS: 0.1)],
      );
      expect(_lines(csv).last.split(',')[1], isEmpty);
    });

    test('writes a finite value for a corrupt one', () {
      // NaN reaches the file as the literal "NaN", which RaceRender rejects.
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 0.1, accelY: double.nan, speedMph: double.infinity),
        ],
      );
      expect(csv, isNot(contains('NaN')));
      expect(csv, isNot(contains('Infinity')));
    });
  });

  group('lap tags', () {
    test('writes a tag before the first row of the following lap', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 0.1, lapNumber: 0),
          _sample(elapsedS: 1.0, lapNumber: 1),
          _sample(elapsedS: 2.0, lapNumber: 2),
        ],
        laps: <ApiLap>[
          _lap(0, durationMs: 163080),
          _lap(1, durationMs: 143070),
        ],
      );

      final List<String> lines = _lines(csv);
      expect(lines[3], '# Lap 0: 00:02:43.08');
      expect(lines[5], '# Lap 1: 00:02:23.07');
    });

    test('numbers from zero, matching the out-lap convention', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 0.1, lapNumber: 0),
          _sample(elapsedS: 1.0, lapNumber: 1),
        ],
        laps: <ApiLap>[_lap(0, durationMs: 60000)],
      );
      expect(csv, contains('# Lap 0:'));
      expect(csv, isNot(contains('# Lap 1:')));
    });

    test('skips a lap that never closed', () {
      // An in-progress lap has no completed time to report.
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 0.1, lapNumber: 0),
          _sample(elapsedS: 1.0, lapNumber: 1),
        ],
        laps: <ApiLap>[_lap(0)],
      );
      expect(csv, isNot(contains('# Lap')));
    });

    test('formats hundredths, not milliseconds', () {
      // A third decimal place is silently mis-parsed rather than rejected.
      expect(RaceRenderCsv.formatLapTime(163089), '00:02:43.08');
      expect(RaceRenderCsv.formatLapTime(3600000), '01:00:00.00');
      expect(RaceRenderCsv.formatLapTime(0), '00:00:00.00');
    });
  });

  group('OBD columns', () {
    test('adds OBD_Update and suffixed channels when data is present', () {
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(
            elapsedS: 0.21,
            obdUpdate: true,
            obd: <String, Object?>{
              'Engine Speed (RPM)': 1694.5,
              'Accelerator Pedal (%)': 30.3,
            },
          ),
        ],
      );

      final List<String> header = _lines(csv)[1].split(',');
      expect(header, contains('OBD_Update'));
      expect(header, contains('Accelerator Pedal (%) *OBD'));
      expect(header, contains('Engine Speed (RPM) *OBD'));
      expect(_lines(csv).last, endsWith('1,30.30,1694.50'));
    });

    test('takes the union of channels across the session', () {
      // A PID that only answered for part of a session still earns a column,
      // and rows without it are blank rather than zero — zero RPM is a real
      // reading.
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(elapsedS: 0.1, obd: <String, Object?>{'A': 1}),
          _sample(elapsedS: 0.2, obd: <String, Object?>{'B': 2}),
        ],
      );

      expect(_lines(csv)[1], endsWith('OBD_Update,A *OBD,B *OBD'));
      expect(_lines(csv)[2], endsWith('0,1.00,'));
      expect(_lines(csv)[3], endsWith('0,,2.00'));
    });

    test('the shape the recorder actually writes comes out sparse', () {
      // What a session with a RaceBox and an adapter produces: a burst of
      // fixes, engine data on the one sample where a reading landed. The
      // blanks are the point — RaceRender interpolates a ` *OBD` column
      // itself, and repeating the value would flatten it into a staircase.
      final String csv = RaceRenderCsv.build(
        samples: <ApiTelemetrySample>[
          _sample(
            elapsedS: 1,
            obdUpdate: true,
            obd: <String, Object?>{'Engine RPM': 3200},
          ),
          _sample(elapsedS: 1.04),
          _sample(elapsedS: 1.08),
          _sample(
            elapsedS: 1.12,
            obdUpdate: true,
            obd: <String, Object?>{'Engine RPM': 3450},
          ),
        ],
      );

      final List<String> rows = _lines(csv).skip(2).toList();
      expect(rows, hasLength(4));
      expect(rows[0], endsWith('1,3200.00'));
      expect(rows[1], endsWith('0,'));
      expect(rows[2], endsWith('0,'));
      expect(rows[3], endsWith('1,3450.00'));
    });
  });

  group('file name', () {
    test('slugs the track and stamps the start time', () {
      expect(
        RaceRenderCsv.fileName(
          trackName: 'Barber Motorsports Park',
          startedAt: DateTime(2026, 7, 20, 9, 5),
        ),
        'orion-barber-motorsports-park-20260720-0905.csv',
      );
    });

    test('falls back when the track is unknown', () {
      expect(
        RaceRenderCsv.fileName(startedAt: DateTime(2026, 1, 2, 3, 4)),
        'orion-session-20260102-0304.csv',
      );
    });
  });
}
