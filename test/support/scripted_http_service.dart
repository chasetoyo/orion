import 'dart:async';
import 'dart:typed_data';

import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/http/http_service.dart';

/// An [HttpService] that answers from a script, in order.
///
/// Each entry is either a decoded JSON body (a `Map` or `List`) or an
/// [AppFailure] to return as an [Err]. Because features depend on the interface
/// rather than on Dio, this is all a provider test needs — no adapter, no
/// serialization, no platform channel.
class ScriptedHttpService implements HttpService {
  ScriptedHttpService(this.script, {this.routes = const <String, Object?>{}});

  final List<Object?> script;

  /// Answers keyed by a path suffix, consulted before [script].
  ///
  /// The ordered script is fine for a screen that makes one request, and
  /// misleading for one that makes several: a summary screen fires at laps,
  /// opportunities and its own summary without promising an order, so a test
  /// asserting on the second entry in a list is really asserting on a
  /// scheduling detail. Registering by route says what a test means.
  ///
  /// A value here is reusable — a provider re-read after an invalidation asks
  /// again — where a scripted entry is consumed once.
  final Map<String, Object?> routes;

  /// Every path requested, in order, for assertions.
  final List<String> paths = <String>[];

  /// Query parameters per request, with nulls already pruned — matching what
  /// the real transport sends.
  final List<Map<String, Object?>> queries = <Map<String, Object?>>[];

  /// Method and body of every request, for assertions on writes.
  final List<({String method, Object? body})> writes =
      <({String method, Object? body})>[];

  bool closed = false;

  /// Completed by the test to release every in-flight request.
  ///
  /// Without it the scripted responses resolve on the next microtask, so a
  /// widget test can never see the loading frame — which is precisely the
  /// frame worth asserting on for anything that renders a placeholder.
  Completer<void>? gate;

  @override
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) async {
    timeouts.add(timeout);
    await gate?.future;
    return _next<T>('GET', path, null, query, decode);
  }

  @override
  Future<Result<Uint8List>> getBytes(String path, {Duration? timeout}) async {
    timeouts.add(timeout);
    await gate?.future;
    return _next<Uint8List>(
      'GET',
      path,
      null,
      null,
      (Object? body) => body! as Uint8List,
    );
  }

  /// Timeouts requested per request, in order, so a test can assert that a
  /// large upload asked for more than the client's default.
  final List<Duration?> timeouts = <Duration?>[];

  /// Whether each POST asked for a compressed body, in order.
  final List<bool> gzipped = <bool>[];

  @override
  Future<Result<T>> post<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
    String? contentType,
    SendProgress? onSendProgress,
    bool gzipBody = false,
  }) async {
    timeouts.add(timeout);
    gzipped.add(gzipBody);
    onSendProgress?.call(1, 2);
    return _next<T>('POST', path, body, query, decode);
  }

  @override
  Future<Result<T>> put<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
    String? contentType,
  }) async => _next<T>('PUT', path, body, query, decode);

  @override
  Future<Result<T>> delete<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async => _next<T>('DELETE', path, body, query, decode);

  @override
  void close() => closed = true;

  Result<T> _next<T>(
    String method,
    String path,
    Object? body,
    Map<String, Object?>? query,
    ResponseDecoder<T> decode,
  ) {
    paths.add(path);
    writes.add((method: method, body: body));
    queries.add(<String, Object?>{
      for (final MapEntry<String, Object?> e
          in (query ?? const <String, Object?>{}).entries)
        if (e.value != null) e.key: e.value,
    });

    for (final MapEntry<String, Object?> route in routes.entries) {
      if (path.endsWith(route.key)) {
        final Object? answer = route.value;
        if (answer is AppFailure) return Err<T>(answer);
        return Ok<T>(decode(answer));
      }
    }

    if (script.isEmpty) {
      throw StateError('ScriptedHttpService ran out of responses at $path');
    }
    final Object? next = script.removeAt(0);
    if (next is AppFailure) return Err<T>(next);
    return Ok<T>(decode(next));
  }
}
