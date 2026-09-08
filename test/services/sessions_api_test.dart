import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/api/api_timeouts.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/sessions_api.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('SessionsApi.listSessions', () {
    test('reads the sessions array and paginates like tracks', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'sessions': <Object?>[sessionJson()],
          'limit': 100,
          'offset': 0,
          'total_count': 1,
        },
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionPage> result = await api.listSessions();

      expect(result, isA<Ok<ApiSessionPage>>());
      expect(
        (result as Ok<ApiSessionPage>).value.sessions.single.id,
        sessionId,
      );
      expect(http.queries.single['limit'], SessionsApi.pageSize);
      expect(http.queries.single['offset'], 0);
      // Omitted rather than sent empty: no `updated_after` is what asks for a
      // full listing, which is the only response that can reveal a deletion.
      expect(http.queries.single.containsKey('updated_after'), isFalse);
      // A hundred sessions is more than the five seconds an ordinary call
      // gets, so the list asks for its own ceiling.
      expect(http.timeouts.single, ApiTimeouts.bulk);
    });

    test('a null sessions array (Go nil-slice) reads as empty', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'sessions': null, 'total_count': 0},
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionPage> result = await api.listSessions();

      expect((result as Ok<ApiSessionPage>).value.sessions, isEmpty);
    });

    test('updated_after goes out as RFC3339 UTC', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'sessions': <Object?>[], 'total_count': 0},
      ]);

      await SessionsApi(
        http,
      ).listSessions(updatedAfter: DateTime.utc(2026, 9, 7, 18, 22, 2));

      expect(http.queries.single['updated_after'], '2026-09-07T18:22:02.000Z');
    });

    test('a full listing carries no watermark to hand back', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'sessions': <Object?>[sessionJson()],
          'total_count': 1,
        },
      ]);

      final Result<ApiSessionPage> result = await SessionsApi(
        http,
      ).listSessions();

      expect((result as Ok<ApiSessionPage>).value.syncedThrough, isNull);
    });

    test('synced_through is read off the envelope', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'sessions': <Object?>[sessionJson()],
          'total_count': 1,
          'synced_through': '2026-09-07T18:22:02Z',
        },
      ]);

      final Result<ApiSessionPage> result = await SessionsApi(
        http,
      ).listSessions(updatedAfter: DateTime.utc(2026, 9, 7));

      expect(
        (result as Ok<ApiSessionPage>).value.syncedThrough?.toUtc(),
        DateTime.utc(2026, 9, 7, 18, 22, 2),
      );
    });
  });

  group('SessionsApi.summary', () {
    test('a real summary decodes normally', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        summaryJson(),
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionSummary?> result = await api.summary(sessionId);

      expect((result as Ok<ApiSessionSummary?>).value?.bestLapMs, 88412);
    });

    test('a 202 "computing" body is Ok(null), not an error', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        summaryComputingJson(),
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionSummary?> result = await api.summary(sessionId);

      expect(result, isA<Ok<ApiSessionSummary?>>());
      expect((result as Ok<ApiSessionSummary?>).value, isNull);
    });

    test(
      'a "not yet closed"/"not found" 404 is Ok(null), not an Err',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          const NotFoundFailure(),
        ]);
        final SessionsApi api = SessionsApi(http);

        final Result<ApiSessionSummary?> result = await api.summary(sessionId);

        expect(result, isA<Ok<ApiSessionSummary?>>());
        expect((result as Ok<ApiSessionSummary?>).value, isNull);
      },
    );

    test('any other failure still propagates as an Err', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const ServerFailure(statusCode: 500),
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionSummary?> result = await api.summary(sessionId);

      expect(result, isA<Err<ApiSessionSummary?>>());
    });
  });

  group('SessionsApi.laps', () {
    test('decodes the bare array with no envelope', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <Object?>[
          lapJson(lapNumber: 0, id: 'lap-0', durationMs: 41000),
          lapJson(lapNumber: 1, id: 'lap-1', durationMs: 88412),
        ],
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<List<ApiLap>> result = await api.laps(sessionId);

      expect((result as Ok<List<ApiLap>>).value, hasLength(2));
      expect(http.paths.single, contains('/laps'));
    });
  });

  group('SessionsApi.samples', () {
    test('scopes the request to one lap via ?lap=N', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'samples': <Object?>[
            sampleJson(elapsedS: 0, lat: 39.23, lng: -77.97, lapNumber: 1),
          ],
          'session_id': sessionId,
          'limit': 1000,
          'offset': 0,
          'total_count': 1,
        },
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<List<ApiTelemetrySample>> result = await api.samples(
        sessionId,
        lap: 1,
      );

      expect((result as Ok<List<ApiTelemetrySample>>).value, hasLength(1));
      expect(http.queries.single['lap'], 1);
      expect(http.queries.single['limit'], SessionsApi.samplePageSize);
    });

    test('omits lap from the query when fetching unscoped', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{'samples': <Object?>[]},
      ]);
      final SessionsApi api = SessionsApi(http);

      await api.samples(sessionId);

      expect(http.queries.single.containsKey('lap'), isFalse);
    });
  });
}
