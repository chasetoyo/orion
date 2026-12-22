import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';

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
      final ApiSessionSummary value = ApiSessionSummary.fromJson(summaryJson());

      expect(value.bestLapMs, 88412);
      expect(value.lapCount, 8);
      expect(value.scoreVersion, 3);
      expect(value.scoreOverall, 7.6);
      expect(value.scorePace, 6.4);
      expect(value.scoreConsistency, 7.9);
      expect(value.scoreControl, 7.1);
      expect(value.scoreExecution, 8.2);
      expect(value.scoreImprovement, 5.9);
      expect(value.scoreConfidence, 0.71);
      expect(value.paceReferenceMs, 86300);
      expect(
        value.paceReferenceSource,
        PaceReferenceSource.personalBestVehicle,
      );
      expect(value.theoreticalBestMs, 86940);
      expect(value.cleanLapCount, 6);
      expect(value.segmentSource, SegmentSource.splitLines);
      expect(value.cornerCount, 11);
      expect(value.totalDistanceM, 24310.5);
    });

    test('does not throw when score_performance is absent', () {
      // The field is gone from the response entirely. It held a literal null
      // on every session since Phase 0, so there was nothing to migrate off —
      // but a parser that still reached for it would break on a live payload.
      expect(summaryJson().containsKey('score_performance'), isFalse);

      final ApiSessionSummary value = ApiSessionSummary.fromJson(summaryJson());
      expect(value.scorePace, 6.4);
    });

    test('tolerates every score being absent', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        <String, Object?>{'id': 'summary-1', 'session_id': sessionId},
      );

      expect(value.scoreOverall, isNull);
      expect(value.scorePace, isNull);
      expect(value.scoreConfidence, isNull);
      expect(value.bestLapMs, isNull);
      expect(value.lapCount, isNull);
      expect(value.scoreReasons.isEmpty, isTrue);
    });

    test('a null score is null, never zero and never a middle value', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        summaryJson(
          scoreReasons: <String, String>{'score_pace': 'no_reference'},
          overrides: <String, Object?>{'score_pace': null},
        ),
      );

      expect(value.scorePace, isNull);
      expect(value.scorePace, isNot(0.0));
      expect(value.scorePace, isNot(5.0));
      expect(
        value.scoreReasons.reasonFor(SessionScore.pace),
        ScoreReason.noReference,
      );
    });

    test('an unrecognised reason still counts as an explanation', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        summaryJson(
          scoreReasons: <String, String>{'score_control': 'a_new_reason'},
        ),
      );

      // The word is unknown to this build; the fact that the server explained
      // itself is not, and a UI that only checked `reasonFor` would silently
      // fall back to a bare dash the day Perseus names a new one.
      expect(value.scoreReasons.reasonFor(SessionScore.control), isNull);
      expect(value.scoreReasons.hasReasonFor(SessionScore.control), isTrue);
    });

    test('the reasons identify a free drive, apart from a short session', () {
      final ApiSessionSummary free = ApiSessionSummary.fromJson(
        freeDriveSummaryJson(),
      );
      final ApiSessionSummary short = ApiSessionSummary.fromJson(
        summaryJson(
          scoreReasons: <String, String>{'score_pace': 'insufficient_laps'},
          overrides: <String, Object?>{'score_pace': null},
        ),
      );

      // Summaries scored before free drives had a reason of their own.
      const ScoreReasons older = ScoreReasons(<String, String>{
        'score_pace': 'no_laps',
      });

      expect(free.isFreeDrive, isTrue);
      expect(older.isFreeDrive, isTrue);
      expect(short.isFreeDrive, isFalse);
    });

    test('reads the drive stats with or without laps', () {
      final ApiSessionSummary free = ApiSessionSummary.fromJson(
        freeDriveSummaryJson(),
      );
      final ApiSessionSummary circuit = ApiSessionSummary.fromJson(
        summaryJson(),
      );

      expect(free.durationMs, 1_746_500);
      expect(free.avgSpeedMph, 53.6);
      expect(circuit.durationMs, 1_502_300);
      expect(circuit.avgSpeedMph, 68.2);
    });

    test('execution and the gap are derived, not asked for', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(summaryJson());

      expect(value.timeLeftOnTableMs, 88412 - 86940);
      expect(value.execution, closeTo(86940 / 88412, 1e-9));
    });

    test('no theoretical best means no derived figures at all', () {
      final ApiSessionSummary value = ApiSessionSummary.fromJson(
        summaryJson(overrides: <String, Object?>{'theoretical_best_ms': null}),
      );

      expect(value.theoreticalBestMs, isNull);
      expect(value.timeLeftOnTableMs, isNull);
      expect(value.execution, isNull);
    });
  });

  group('SessionScore ranges', () {
    test('Control is scaled against its own compressed range', () {
      // p95 within each 22.5 degree sector biases every sector upward, so
      // Control never approaches zero. Drawing it on a shared 0-10 axis puts
      // it on a shorter ruler than the other three.
      expect(SessionScore.pace.fractionOf(6.4), closeTo(0.64, 1e-9));
      expect(SessionScore.control.floor, 4.6);
      expect(SessionScore.control.ceiling, 9.7);
      expect(
        SessionScore.control.fractionOf(7.1),
        closeTo((7.1 - 4.6) / (9.7 - 4.6), 1e-9),
      );
    });

    test('the overall is never one of the four sub-scores', () {
      expect(SessionScore.subScores, hasLength(4));
      expect(SessionScore.subScores, isNot(contains(SessionScore.overall)));
    });

    test('each score names its own clean-lap threshold', () {
      // Consistency went from 2 to 3 in v2; Improvement needs 4 to fit a
      // trend. Quoting one number at both would be wrong for one of them.
      expect(SessionScore.consistency.minimumCleanLaps, 3);
      expect(SessionScore.improvement.minimumCleanLaps, 4);
      expect(SessionScore.pace.minimumCleanLaps, isNull);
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
      final ApiLap lap = ApiLap.fromJson(lapJson(lapNumber: 2, id: 'lap-2'));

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
