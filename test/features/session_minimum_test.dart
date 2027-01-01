import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/lap_timer/application/session_minimum.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/recorded_session.dart';

void main() {
  bool tooShort({
    SessionType type = SessionType.freeDrive,
    int laps = 0,
    int seconds = 600,
    double metres = 5000,
  }) => isTooShortToKeep(
    type: type,
    completedLaps: laps,
    length: Duration(seconds: seconds),
    distance: Distance.fromMetres(metres),
  );

  test('needs both 30 seconds and 200 metres', () {
    expect(tooShort(seconds: 29), isTrue);
    expect(tooShort(metres: 199), isTrue);
    expect(tooShort(seconds: 30, metres: 200), isFalse);
  });

  test('a completed lap always counts', () {
    expect(
      tooShort(type: SessionType.circuit, laps: 1, seconds: 20, metres: 150),
      isFalse,
    );
    expect(tooShort(type: SessionType.circuit, seconds: 20), isTrue);
  });

  test('a drag run and a hill climb are short by design', () {
    expect(tooShort(type: SessionType.drag, seconds: 12), isFalse);
    expect(tooShort(type: SessionType.hillClimb, seconds: 25), isFalse);
  });

  group('a recording read back from the phone', () {
    final DateTime start = DateTime.utc(2027);

    /// A minute of samples, [step] degrees of latitude apart.
    bool recordingTooShort({required double step, required double speedMph}) =>
        isRecordingTooShort(
          RecordedSession(
            id: 'rec',
            startedAt: start,
            createdAt: start,
            uploadState: RecordingUploadState.recording,
            sessionType: SessionType.freeDrive,
          ),
          samples: <RecordedSample>[
            for (int i = 0; i <= 60; i++)
              RecordedSample(
                lapNumber: 0,
                elapsedS: i + 0.001,
                lat: 39 + step * i,
                lng: -77,
                speedMph: speedMph,
                recordedAt: start.add(Duration(seconds: i)),
              ),
          ],
          laps: const <RecordedLap>[],
        );

    test('sitting still is too short, however long it lasts', () {
      expect(recordingTooShort(step: 0, speedMph: 0), isTrue);
    });

    test('a drive whose speed was never reported is kept', () {
      expect(recordingTooShort(step: 0.0002, speedMph: 0), isFalse);
    });
  });
}
