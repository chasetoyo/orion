import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/api/api_timeouts.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/import_result.dart';
import 'package:orion/services/api/sessions_api.dart';

import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  group('SessionsApi.importFile', () {
    test(
      'sends the bytes, drops unset options, reads the resolution',
      () async {
        final ScriptedHttpService http = ScriptedHttpService(<Object?>[
          <String, Object?>{
            'already_imported': true,
            'dry_run': true,
            'warnings': <Object?>['skipped 3 rows'],
            'recording': <String, Object?>{'laps': 4, 'skipped_rows': 3},
            'track': <String, Object?>{
              'outcome': 'matched',
              'track_config_id': 'c1',
              'start_line_distance_m': 12.5,
            },
          },
        ]);

        final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 0xac]);
        final Result<ImportResult> result = await SessionsApi(http).importFile(
          bytes,
          fileName: 'day.vbo',
          dryRun: true,
          layoutName: 'Club',
        );

        final ImportResult value = (result as Ok<ImportResult>).value;
        expect(http.paths.single, ApiEndpoints.sessionImport);
        expect(http.writes.single.body, same(bytes));
        expect(http.queries.single, <String, Object?>{
          'filename': 'day.vbo',
          'dry_run': true,
          'layout_name': 'Club',
        });
        expect(value.alreadyImported, isTrue);
        expect(value.session, isNull);
        expect(value.warnings, <String>['skipped 3 rows']);
        expect(value.recording?.laps, 4);
        expect(value.track.startLineDistanceM, 12.5);
        expect(value.track.trackConfigId, 'c1');
        expect(value.track.outcome, ImportOutcome.matched);
      },
    );

    test('a file the server refuses is about the file', () async {
      for (final (int status, SessionImportFailureReason reason)
          in <(int, SessionImportFailureReason)>[
            (400, SessionImportFailureReason.unreadable),
            (413, SessionImportFailureReason.tooLarge),
          ]) {
        final Result<ImportResult> result = await SessionsApi(
          ScriptedHttpService(<Object?>[ServerFailure(statusCode: status)]),
        ).importFile(Uint8List(1), fileName: 'day.vbo');

        final AppFailure failure = (result as Err<ImportResult>).failure;
        expect((failure as SessionImportFailure).reason, reason);
      }
    });
  });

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

    test('a watermark on the envelope is ignored, not stored', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        <String, Object?>{
          'sessions': <Object?>[sessionJson()],
          'total_count': 1,
          'synced_through': '2026-09-07T18:22:02Z',
        },
      ]);

      final Result<ApiSessionPage> result = await SessionsApi(
        http,
      ).listSessions();

      // Nothing sends `updated_after`, so nothing needs the watermark that
      // would be sent back with it.
      expect((result as Ok<ApiSessionPage>).value.sessions, hasLength(1));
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

    test('a 404 stays an Err — it is not a summary on its way', () async {
      final ScriptedHttpService http = ScriptedHttpService(<Object?>[
        const NotFoundFailure(),
      ]);
      final SessionsApi api = SessionsApi(http);

      final Result<ApiSessionSummary?> result = await api.summary(sessionId);

      expect(
        (result as Err<ApiSessionSummary?>).failure,
        isA<NotFoundFailure>(),
      );
    });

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
