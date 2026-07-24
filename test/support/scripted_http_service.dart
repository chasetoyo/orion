import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/core/result/result.dart';
import 'package:raceline/services/http/http_service.dart';

/// An [HttpService] that answers from a script, in order.
///
/// Each entry is either a decoded JSON body (a `Map` or `List`) or an
/// [AppFailure] to return as an [Err]. Because features depend on the interface
/// rather than on Dio, this is all a provider test needs — no adapter, no
/// serialization, no platform channel.
class ScriptedHttpService implements HttpService {
  ScriptedHttpService(this.script);

  final List<Object?> script;

  /// Every path requested, in order, for assertions.
  final List<String> paths = <String>[];

  /// Method and body of every request, for assertions on writes.
  final List<({String method, Object? body})> writes =
      <({String method, Object? body})>[];

  bool closed = false;

  @override
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async => _next<T>('GET', path, null, decode);

  @override
  Future<Result<T>> post<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async => _next<T>('POST', path, body, decode);

  @override
  Future<Result<T>> put<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async => _next<T>('PUT', path, body, decode);

  @override
  Future<Result<T>> delete<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async => _next<T>('DELETE', path, body, decode);

  @override
  void close() => closed = true;

  Result<T> _next<T>(
    String method,
    String path,
    Object? body,
    ResponseDecoder<T> decode,
  ) {
    paths.add(path);
    writes.add((method: method, body: body));

    if (script.isEmpty) {
      throw StateError('ScriptedHttpService ran out of responses at $path');
    }
    final Object? next = script.removeAt(0);
    if (next is AppFailure) return Err<T>(next);
    return Ok<T>(decode(next));
  }
}
