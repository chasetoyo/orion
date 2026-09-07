import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/api/models/driver_history.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/api/sessions_api.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('opportunities', () {
    test('an empty list is a success, not a failure', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[emptyOpportunitiesJson()]),
      );

      final Result<ApiSessionOpportunities> result = await api.opportunities(
        sessionId,
      );

      // A layout with no split lines and no corners answers 200 with nothing
      // in it. That is "not available at this track", and a screen must be
      // able to tell it apart from a request that failed.
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.isEmpty, isTrue);
      expect(result.valueOrNull!.segmentSource, isNull);
    });

    test('reads the ranking with the laps behind it', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[opportunitiesJson()]),
      );

      final ApiSessionOpportunities value = (await api.opportunities(
        sessionId,
      )).valueOrNull!;

      expect(value.opportunities.first.segmentIndex, 4);
      expect(value.opportunities.first.lossMs, 420);
      expect(value.opportunities.first.lapCount, 9);
      expect(value.segmentSource, SegmentSource.splitLines);
      expect(value.theoreticalBestMs, 86940);
    });
  });

  group('delta', () {
    test('sends nothing the caller did not choose', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        deltaJson(),
      ]);

      await SessionsApi(http).delta(sessionId);

      // The server's defaults are the last clean lap against the session
      // best. Filling in a lap number here would risk comparing the best lap
      // against itself and drawing a flat line — the exact trap those
      // defaults exist to avoid.
      expect(http.queries.single, isEmpty);
    });

    test('a named reference lap travels as the reference parameter', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        deltaJson(),
      ]);

      await SessionsApi(http).delta(sessionId, lap: 7, referenceLap: 3);

      expect(http.queries.single, <String, Object?>{
        'lap': 7,
        'reference': '3',
      });
    });

    test('a source reference travels as its wire name', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        deltaJson(),
      ]);

      await SessionsApi(
        http,
      ).delta(sessionId, reference: DeltaSource.personalBest);

      expect(http.queries.single, <String, Object?>{
        'reference': 'personal_best',
      });
    });

    test('a lap compared against itself is refused before it is sent', () {
      final SessionsApi api = SessionsApi(ScriptedHttpService(<Object?>[]));

      expect(
        () => api.delta(sessionId, lap: 7, referenceLap: 7),
        throwsA(isA<AssertionError>()),
      );
    });

    test('every array is indexed by the same grid', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[deltaJson()]),
      );

      final ApiSessionDelta value = (await api.delta(sessionId)).valueOrNull!;

      expect(value.length, 4);
      expect(value.distanceM, hasLength(4));
      expect(value.deltaMs, hasLength(4));
      expect(value.speedMph, hasLength(4));
      expect(value.referenceSpeedMph, hasLength(4));
      expect(value.path, hasLength(4));
      expect(value.referencePath, hasLength(4));
      // Negative is faster than the reference, and the trace opens at zero.
      expect(value.deltaMs.first, 0);
      expect(value.deltaMs[2], -31);
      expect(value.reference.source, DeltaSource.sessionBest);
    });

    test(
      'a short parallel array shortens the grid rather than overrunning',
      () async {
        final Map<String, Object?> truncated = deltaJson()
          ..['speed_mph'] = <double>[60.0, 74.5];

        final SessionsApi api = SessionsApi(
          ScriptedHttpService(<Object?>[truncated]),
        );

        final ApiSessionDelta value = (await api.delta(sessionId)).valueOrNull!;

        // Nothing downstream bounds-checks every index, so the grid is the
        // shortest array rather than the longest.
        expect(value.length, 2);
        expect(value.finalDeltaMs, -12);
      },
    );

    test('a 400 becomes an analysis failure, not a server error', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[
          const ServerFailure(
            statusCode: 400,
            serverMessage: 'invalid request',
          ),
        ]),
      );

      final AppFailure? failure = (await api.delta(sessionId)).failureOrNull;

      // Perseus flattens every bad-request cause on these routes to one opaque
      // body, so the transport can only say "this comparison can't be made".
      // Sharpening it to "this track has no racing line" needs the layout,
      // which only the controller holds.
      expect(failure, isA<AnalysisFailure>());
      expect(
        (failure! as AnalysisFailure).reason,
        AnalysisFailureReason.invalidComparison,
      );
    });

    test('a 404 is no clean laps, not a missing session', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[const NotFoundFailure()]),
      );

      final AppFailure? failure = (await api.delta(sessionId)).failureOrNull;

      expect(
        (failure! as AnalysisFailure).reason,
        AnalysisFailureReason.noCleanLaps,
      );
    });

    test('a 501 says the server, not the recording, is the problem', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[const ServerFailure(statusCode: 501)]),
      );

      final AppFailure? failure = (await api.delta(sessionId)).failureOrNull;

      expect(
        (failure! as AnalysisFailure).reason,
        AnalysisFailureReason.notAvailable,
      );
    });

    test('a transport failure stays a transport failure', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[const NetworkFailure()]),
      );

      // Being offline says nothing about the session, and dressing it up as
      // "this track can't do comparisons" would send a driver looking for a
      // problem that isn't there.
      expect((await api.delta(sessionId)).failureOrNull, isA<NetworkFailure>());
    });
  });

  group('corners', () {
    test('the ranking is in mph and stays in mph', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[sessionCornersJson()]),
      );

      final ApiSessionCorners value = (await api.corners(
        sessionId,
      )).valueOrNull!;

      expect(value.summaries.single.deficitMph, 4.0);
      expect(value.summaries.single.bestMinSpeedMph, 46.0);
      expect(value.summaries.single.medianMinSpeedMph, 42.0);
      // Brake point counts metres BEFORE the apex, so the best lap braking at
      // 104 m where the typical lap brakes at 120 m braked *later*.
      expect(value.summaries.single.brakePointShiftM, 16.0);
    });

    test('every lap through one corner comes back in lap order', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[sessionCornersJson()]),
      );

      final ApiSessionCorners value = (await api.corners(
        sessionId,
      )).valueOrNull!;

      expect(value.lapsThrough(2).map((ApiLapCorner c) => c.lapNumber), <int>[
        3,
        7,
      ]);
      expect(value.lapsThrough(9), isEmpty);
    });
  });

  group('gg', () {
    test('an unaligned session says so rather than hiding it', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[ggJson(aligned: false)]),
      );

      final ApiSessionGg value = (await api.gg(sessionId)).valueOrNull!;

      expect(value.aligned, isFalse);
      // Both null when alignment failed — there is no rotation to report.
      expect(value.rotationRad, isNull);
      expect(value.rotationConfidence, isNull);
      // The picture is still real; only its orientation is meaningless.
      expect(value.peakG, 1.18);
      expect(value.sectors, hasLength(4));
    });

    test('roundness is the figure Control reads', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[ggJson()]),
      );

      final ApiSessionGg value = (await api.gg(sessionId)).valueOrNull!;

      expect(value.roundness, 0.62);
      expect(value.rotationConfidence, 0.78);
    });
  });

  group('trace', () {
    test('asks for the channel and leaves the rest to the server', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        traceJson(),
      ]);

      await SessionsApi(http).trace(sessionId);

      // No lap means the whole session, which is the endpoint's own default
      // and the right one for a session-level heatmap.
      expect(http.queries.single, <String, Object?>{'channel': 'speed'});
    });

    test('carries its own colour scale', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[traceJson()]),
      );

      final ApiSessionTrace value = (await api.trace(sessionId)).valueOrNull!;

      expect(value.min, 38.1);
      expect(value.max, 118.4);
      expect(value.channel, TraceChannel.speed);
      expect(value.points, hasLength(2));
    });
  });

  group('history', () {
    test('a best without a vehicle is a category, not missing data', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[
          <String, Object?>{
            'bests': <Map<String, Object?>>[
              personalBestJson(),
              personalBestJson(id: 'pb-2', withVehicle: false),
            ],
          },
        ]),
      );

      final List<ApiPersonalBest> bests =
          (await api.personalBests()).valueOrNull!;

      expect(bests, hasLength(2));
      expect(bests.first.vehicleName, 'Miata');
      expect(bests.first.hasNoVehicle, isFalse);
      // A lap in an unknown car isn't comparable to one in a known car, and
      // the server's uniqueness rule treats the absence as its own value.
      expect(bests.last.hasNoVehicle, isTrue);
      expect(bests.last.vehicleName, isNull);
      // The names are joined in, so a row renders without four more requests.
      expect(bests.last.trackName, 'Summit Point');
      expect(bests.last.configName, 'Main Circuit');
    });

    test('one session means no trend, which is not zero improvement', () async {
      final Map<String, Object?> single = progressJson()
        ..remove('improvement_ms')
        ..['points'] = <Map<String, Object?>>[
          (progressJson()['points']! as List<Object?>).first
              as Map<String, Object?>,
        ];

      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[single]),
      );

      final ApiProgress value = (await api.progress(
        trackConfigId: trackConfigId,
      )).valueOrNull!;

      expect(value.improvementMs, isNull);
      expect(value.improvementMs, isNot(0));
      expect(value.hasTrend, isFalse);
    });

    test('a full progression carries its improvement', () async {
      final SessionsApi api = SessionsApi(
        ScriptedHttpService(<Object?>[progressJson()]),
      );

      final ApiProgress value = (await api.progress(
        trackConfigId: trackConfigId,
      )).valueOrNull!;

      // Positive means faster now.
      expect(value.improvementMs, 1240);
      expect(value.personalBestMs, 88412);
      expect(value.hasTrend, isTrue);
      expect(value.points, hasLength(2));
    });

    test('progress omits vehicle_id rather than sending it empty', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        progressJson(),
      ]);

      await SessionsApi(http).progress(trackConfigId: trackConfigId);

      // Absent means every vehicle; empty means the sessions recorded without
      // one. They are different queries server-side, so a null must not
      // become an empty string on the way out.
      expect(http.queries.single, <String, Object?>{
        'track_config_id': trackConfigId,
      });
    });

    test('progress sends an explicit vehicle when one is chosen', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        progressJson(),
      ]);

      await SessionsApi(
        http,
      ).progress(trackConfigId: trackConfigId, vehicleId: 'vehicle-1');

      expect(http.queries.single, <String, Object?>{
        'track_config_id': trackConfigId,
        'vehicle_id': 'vehicle-1',
      });
    });
  });
}
