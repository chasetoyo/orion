import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:dio/dio.dart' hide ResponseDecoder;
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/config/app_config.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/http/auth_token_provider.dart';
import 'package:orion/services/http/dio/dio_http_service.dart';
import 'package:orion/services/http/http_service.dart';

/// Answers requests from a scripted list, so the transport can be exercised
/// without a server.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.responses, {this.error});

  /// One entry per expected request, in order.
  final List<ResponseBody> responses;

  /// Thrown instead of answering, to exercise the transport-error paths.
  final DioException? error;

  final List<RequestOptions> received = <RequestOptions>[];

  /// What went over the wire for each request.
  final List<Uint8List> bodies = <Uint8List>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    received.add(options);
    final BytesBuilder body = BytesBuilder();
    await requestStream?.forEach(body.add);
    bodies.add(body.takeBytes());
    if (error != null) throw error!;
    return responses.removeAt(0);
  }

  @override
  void close({bool force = false}) {}
}

class _StubTokenProvider implements AuthTokenProvider {
  _StubTokenProvider(this.tokens, {this.offline});

  /// Returned in order; running out means "no token available".
  final List<String?> tokens;

  /// Returned once [tokens] runs out, when set.
  final AppFailure? offline;

  final List<bool> refreshRequests = <bool>[];
  bool authenticationLost = false;

  @override
  Future<Result<String?>> token({bool forceRefresh = false}) async {
    refreshRequests.add(forceRefresh);
    if (tokens.isEmpty && offline != null) return Err<String?>(offline!);
    return Ok<String?>(tokens.isEmpty ? null : tokens.removeAt(0));
  }

  @override
  Future<void> onAuthenticationLost() async => authenticationLost = true;
}

const AppConfig _config = AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://perseus.test',
  connectTimeout: Duration(seconds: 1),
  receiveTimeout: Duration(seconds: 1),
  firebaseAuthEmulatorHost: '',
  mapboxToken: '',
  clarityProjectId: '',
);

/// The production client, with the network swapped for [adapter].
DioHttpService _service(_ScriptedAdapter adapter, _StubTokenProvider tokens) {
  final Dio dio = DioHttpService.buildClient(
    config: _config,
    tokenProvider: tokens,
  )..httpClientAdapter = adapter;
  return DioHttpService(dio);
}

ResponseBody _json(Object? body, int status) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

String _id(Map<String, Object?> json) => json['id']! as String;

void main() {
  group('DioHttpService', () {
    test('decodes a 200 body into the requested type', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'id': 'abc'}, 200),
        ]),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<String> result = await http.get<String>(
        '/api/v1/users/me',
        decode: Decode.object<String>(_id),
      );

      expect(result.valueOrNull, 'abc');
    });

    test('reports how much of a posted body has been sent', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[_json(<String, Object?>{}, 200)]),
        _StubTokenProvider(<String?>['t0']),
      );
      final List<int> sent = <int>[];
      int? size;

      await http.post<void>(
        '/api/v1/sessions/backfill',
        body: <String, Object?>{'samples': 'x' * 10000},
        decode: Decode.nothing,
        onSendProgress: (int bytes, int total) {
          sent.add(bytes);
          size = total;
        },
      );

      expect(sent.length, greaterThan(1));
      expect(sent.first, lessThan(size!));
      expect(sent.last, size);
    });

    test('gzips a body when asked, and again on the 401 replay', () async {
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{}, 401),
        _json(<String, Object?>{}, 200),
      ]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>['t0', 't1']),
      );
      final Map<String, Object?> body = <String, Object?>{'samples': 'x' * 999};

      final Result<void> result = await http.post<void>(
        '/api/v1/sessions/backfill',
        body: body,
        decode: Decode.nothing,
        gzipBody: true,
      );

      expect(result, isA<Ok<void>>());
      expect(adapter.received, hasLength(2));
      for (int i = 0; i < 2; i++) {
        expect(adapter.received[i].headers['Content-Encoding'], 'gzip');
        expect(adapter.received[i].contentType, startsWith('application/json'));
        expect(jsonDecode(utf8.decode(gzip.decode(adapter.bodies[i]))), body);
      }
    });

    test('attaches the bearer token to authenticated requests', () async {
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{}, 200),
      ]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>['t0']),
      );

      await http.get<void>('/api/v1/users/me', decode: Decode.nothing);

      expect(adapter.received.single.headers['Authorization'], 'Bearer t0');
    });

    test('sends and receives a file as it is', () async {
      final Uint8List image = Uint8List.fromList(<int>[0xFF, 0xD8, 0, 0x7B]);
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{'id': 'abc'}, 200),
        ResponseBody.fromBytes(image, 200),
        _json(<String, Object?>{'error': 'photo not found'}, 404),
      ]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>['t0', 't0', 't0']),
      );

      await http.put<String>(
        '/photo',
        body: image,
        contentType: 'application/octet-stream',
        decode: Decode.object<String>(_id),
      );
      expect(adapter.received.first.data, image);
      expect(
        adapter.received.first.headers[Headers.contentTypeHeader],
        'application/octet-stream',
      );

      expect((await http.getBytes('/photo')).valueOrNull, image);
      expect(
        (await http.getBytes('/photo')).failureOrNull,
        isA<NotFoundFailure>(),
      );
    });

    test('omits the token when the request opts out of auth', () async {
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{'status': 'ok'}, 200),
      ]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>['t0']),
      );

      await http.get<void>(
        '/health',
        decode: Decode.nothing,
        authenticated: false,
      );

      expect(
        adapter.received.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('drops null query parameters', () async {
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{}, 200),
      ]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>['t0']),
      );

      await http.get<void>(
        '/api/v1/sessions',
        decode: Decode.nothing,
        query: <String, Object?>{'limit': 20, 'status': null},
      );

      expect(adapter.received.single.queryParameters, <String, Object?>{
        'limit': 20,
      });
    });

    test('retries once with a refreshed token after a 401', () async {
      final _StubTokenProvider tokens = _StubTokenProvider(<String?>[
        'stale',
        'fresh',
      ]);
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{'error': 'expired'}, 401),
        _json(<String, Object?>{'id': 'abc'}, 200),
      ]);
      final DioHttpService http = _service(adapter, tokens);

      final Result<String> result = await http.get<String>(
        '/api/v1/users/me',
        decode: Decode.object<String>(_id),
      );

      expect(result.valueOrNull, 'abc');
      expect(tokens.refreshRequests, <bool>[false, true]);
      expect(adapter.received.last.headers['Authorization'], 'Bearer fresh');
      expect(tokens.authenticationLost, isFalse);
    });

    test('gives up and reports the session lost after a second 401', () async {
      final _StubTokenProvider tokens = _StubTokenProvider(<String?>[
        'stale',
        'also-stale',
      ]);
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'error': 'expired'}, 401),
          _json(<String, Object?>{'error': 'expired'}, 401),
        ]),
        tokens,
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/users/me',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<UnauthorizedFailure>());
      expect(tokens.authenticationLost, isTrue);
    });

    test('a refresh that yields no token does not end the session', () async {
      final _StubTokenProvider tokens = _StubTokenProvider(<String?>['stale']);
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'error': 'expired'}, 401),
        ]),
        tokens,
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/users/me',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<UnauthorizedFailure>());
      expect(tokens.refreshRequests, <bool>[false, true]);
      expect(tokens.authenticationLost, isFalse);
    });

    test('sends nothing when the token could not be fetched', () async {
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[]);
      final DioHttpService http = _service(
        adapter,
        _StubTokenProvider(<String?>[], offline: const TimeoutFailure()),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/users/me',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<TimeoutFailure>());
      expect(adapter.received, isEmpty);
    });

    test('going offline during the 401 retry is not a rejection', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'error': 'expired'}, 401),
        ]),
        _StubTokenProvider(<String?>['stale'], offline: const NetworkFailure()),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/users/me',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<NetworkFailure>());
    });

    test('a 403 is not a session problem', () async {
      final _StubTokenProvider tokens = _StubTokenProvider(<String?>['t0']);
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        _json(<String, Object?>{'error': 'forbidden'}, 403),
      ]);

      final Result<void> result = await _service(
        adapter,
        tokens,
      ).delete<void>('/api/v1/tracks/theirs', decode: Decode.nothing);

      expect(result.failureOrNull, isA<ForbiddenFailure>());
      expect(adapter.received, hasLength(1));
      expect(tokens.refreshRequests, <bool>[false]);
      expect(tokens.authenticationLost, isFalse);
    });

    test('requests rejected together each refresh and retry once', () async {
      const int count = 3;
      final _StubTokenProvider tokens = _StubTokenProvider(
        List<String?>.filled(count * 2, 'token', growable: true),
      );
      // One answer more would be needed for any request to try a third time.
      final _ScriptedAdapter adapter = _ScriptedAdapter(<ResponseBody>[
        for (int i = 0; i < count * 2; i++)
          _json(<String, Object?>{'error': 'invalid token'}, 401),
      ]);
      final DioHttpService http = _service(adapter, tokens);

      final List<Result<void>> results =
          await Future.wait(<Future<Result<void>>>[
            for (int i = 0; i < count; i++)
              http.get<void>('/api/v1/tracks/$i', decode: Decode.nothing),
          ]);

      expect(
        results.map((Result<void> r) => r.failureOrNull),
        everyElement(isA<UnauthorizedFailure>()),
      );
      expect(adapter.received, hasLength(count * 2));
      expect(
        tokens.refreshRequests.where((bool forced) => forced),
        hasLength(count),
      );
    });

    test('maps 404 to NotFoundFailure', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'error': 'no such track'}, 404),
        ]),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/tracks/nope',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<NotFoundFailure>());
    });

    test('carries the server message on a 5xx', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[
          _json(<String, Object?>{'error': 'db down'}, 503),
        ]),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/tracks',
        decode: Decode.nothing,
      );

      final AppFailure? failure = result.failureOrNull;
      expect(failure, isA<ServerFailure>());
      expect((failure! as ServerFailure).statusCode, 503);
      expect((failure as ServerFailure).serverMessage, 'db down');
    });

    test('maps a connection error to NetworkFailure', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(
          <ResponseBody>[],
          error: DioException.connectionError(
            requestOptions: RequestOptions(),
            reason: 'offline',
          ),
        ),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/tracks',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<NetworkFailure>());
    });

    test('maps a receive timeout to TimeoutFailure', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(
          <ResponseBody>[],
          error: DioException.receiveTimeout(
            timeout: const Duration(seconds: 1),
            requestOptions: RequestOptions(),
          ),
        ),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<void> result = await http.get<void>(
        '/api/v1/tracks',
        decode: Decode.nothing,
      );

      expect(result.failureOrNull, isA<TimeoutFailure>());
    });

    test('reports an unexpected body shape as a ServerFailure', () async {
      final DioHttpService http = _service(
        _ScriptedAdapter(<ResponseBody>[_json(<Object?>[], 200)]),
        _StubTokenProvider(<String?>['t0']),
      );

      final Result<String> result = await http.get<String>(
        '/api/v1/users/me',
        decode: Decode.object<String>(_id),
      );

      expect(result.failureOrNull, isA<ServerFailure>());
    });
  });

  group('Decode', () {
    test('list decodes a bare JSON array', () {
      final List<int> decoded =
          Decode.list<int>((Map<String, Object?> json) => json.length)(
            <Object?>[
              <String, Object?>{},
              <String, Object?>{'a': 1},
            ],
          );

      expect(decoded, <int>[0, 1]);
    });

    test('listAt decodes an array nested under a key', () {
      final List<String> decoded =
          Decode.listAt<String>(
            'tracks',
            (Map<String, Object?> json) => json['name']! as String,
          )(<String, Object?>{
            'tracks': <Object?>[
              <String, Object?>{'name': 'Laguna Seca'},
            ],
          });

      expect(decoded, <String>['Laguna Seca']);
    });

    test('listAt yields an empty list when the key is absent', () {
      final List<String> decoded = Decode.listAt<String>(
        'tracks',
        (Map<String, Object?> json) => json['name']! as String,
      )(<String, Object?>{});

      expect(decoded, isEmpty);
    });
  });
}
