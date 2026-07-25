import 'package:flutter_test/flutter_test.dart';
import 'package:raceline/services/api/models/api_session.dart';

import '../support/session_fixtures.dart';

void main() {
  group('SessionStatus', () {
    test('maps every known wire value', () {
      expect(SessionStatus.fromApi('staging'), SessionStatus.staging);
      expect(SessionStatus.fromApi('active'), SessionStatus.active);
      expect(SessionStatus.fromApi('closed'), SessionStatus.closed);
      expect(SessionStatus.fromApi('historical'), SessionStatus.historical);
    });

    test('maps an unrecognised or absent value to null, not a throw', () {
      expect(SessionStatus.fromApi('cancelled'), isNull);
      expect(SessionStatus.fromApi(null), isNull);
      expect(SessionStatus.fromApi(''), isNull);
    });
  });

  group('ApiSession.fromJson', () {
    test('reads a closed session', () {
      final ApiSession value = ApiSession.fromJson(sessionJson());

      expect(value.id, sessionId);
      expect(value.status, SessionStatus.closed);
      expect(value.trackConfigId, trackConfigId);
      expect(value.isOpen, isFalse);
    });

    test('a null track_config_id is a real state, not a parse failure', () {
      final ApiSession value = ApiSession.fromJson(
        sessionJson(trackConfigId: null),
      );

      expect(value.trackConfigId, isNull);
    });

    test('an active session has no ended_at and is open', () {
      final ApiSession value = ApiSession.fromJson(
        sessionJson(status: 'active'),
      );

      expect(value.endedAt, isNull);
      expect(value.isOpen, isTrue);
    });
  });

  group('ApiSessionSummary.fromJson', () {
    test('reads every scored field', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        summaryJson(),
      );

      expect(value.bestLapMs, 88412);
      expect(value.lapCount, 8);
      expect(value.scoreOverall, 7.6);
      expect(value.scorePerformance, 8.1);
      expect(value.scoreConsistency, 7.9);
      expect(value.scoreHandling, 6.8);
    });

    test('tolerates every score being absent', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        <String, Object?>{'id': 'summary-1', 'session_id': sessionId},
      );

      expect(value.scoreOverall, isNull);
      expect(value.bestLapMs, isNull);
      expect(value.lapCount, isNull);
    });
  });

  group('ApiLap.fromJson', () {
    test('lap_number 0 is the out-lap, not a missing value', () {
      final ApiLap lap = ApiLap.fromJson(
        lapJson(lapNumber: 0, id: 'lap-0', durationMs: 42000),
      );

      expect(lap.lapNumber, 0);
      expect(lap.isOutLap, isTrue);
    });

    test('a racing lap is not the out-lap', () {
      final ApiLap lap = ApiLap.fromJson(
        lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412),
      );

      expect(lap.isOutLap, isFalse);
      expect(lap.isClosed, isTrue);
    });

    test('an unclosed lap has no duration or end time', () {
      final ApiLap lap = ApiLap.fromJson(
        lapJson(lapNumber: 2, id: 'lap-2'),
      );

      expect(lap.durationMs, isNull);
      expect(lap.endedAt, isNull);
      expect(lap.isClosed, isFalse);
    });
  });

  group('ApiTelemetrySample.fromJson', () {
    test('reads position and both cornering axes', () {
      final ApiTelemetrySample sample = ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 12.5, lat: 39.23, lng: -77.97, accelY: 0.85),
      );

      expect(sample.elapsedS, 12.5);
      expect(sample.position.latitude, 39.23);
      expect(sample.position.longitude, -77.97);
      expect(sample.accelY, 0.85);
    });

    test('a legitimate zero is not confused with a missing value', () {
      final ApiTelemetrySample sample = ApiTelemetrySample.fromJson(
        sampleJson(elapsedS: 0, lat: 0, lng: 0),
      );

      expect(sample.elapsedS, 0);
      expect(sample.accelX, 0);
    });

    test('lap_number is nullable — absent before the first split', () {
      final Map<String, Object?> json = sampleJson(elapsedS: 1, lat: 1, lng: 1)
        ..remove('lap_number');
      final ApiTelemetrySample sample = ApiTelemetrySample.fromJson(json);

      expect(sample.lapNumber, isNull);
    });
  });
}
