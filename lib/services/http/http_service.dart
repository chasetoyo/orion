import 'dart:typed_data';

import '../../core/result/result.dart';

/// Turns a decoded JSON body into a domain object.
typedef ResponseDecoder<T> = T Function(Object? body);

/// Bytes of a request body sent so far, out of [total].
typedef SendProgress = void Function(int sent, int total);

/// The app's entire dependency on an HTTP client.
///
/// Features call this, never Dio. Swapping the client (to `package:http`,
/// `chopper`, a mock, a replay recorder) is one new implementation plus one
/// line in `http_providers.dart`.
///
/// Implementations must never throw across this boundary — transport errors
/// and non-2xx responses come back as an [Err] carrying an [AppFailure].
abstract interface class HttpService {
  /// [timeout] overrides the client's configured receive timeout for this one
  /// request — see `services/api/api_timeouts.dart` for who asks and why.
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated,
    Duration? timeout,
  });

  /// Fetches a file, such as an image, instead of a JSON document.
  Future<Result<Uint8List>> getBytes(String path, {Duration? timeout});

  /// [timeout] overrides the client's configured send and receive timeouts
  /// for this one request.
  ///
  /// Exists for session backfill, which is a single unchunkable upload of
  /// every sample in a session — thousands of rows that the server inserts
  /// one at a time and then summarises, all inside the request. Five seconds
  /// is nowhere near enough, and raising the default globally would make
  /// every ordinary call hang for minutes when the network is bad.
  ///
  /// [onSendProgress] hears how much of the body has gone out. The last call
  /// means the body is sent, not that the server has answered.
  ///
  /// [gzipBody] sends the JSON compressed. Only for a route that takes it.
  Future<Result<T>> post<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated,
    Duration? timeout,
    String? contentType,
    SendProgress? onSendProgress,
    bool gzipBody,
  });

  Future<Result<T>> put<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated,
    Duration? timeout,
    String? contentType,
  });

  Future<Result<T>> delete<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated,
  });

  /// Closes underlying connections.
  void close();
}

/// Ready-made decoders for the shapes Perseus returns.
abstract final class Decode {
  /// For 204s and endpoints whose body we ignore.
  static void nothing(Object? _) {}

  /// A single JSON object.
  static ResponseDecoder<T> object<T>(
    T Function(Map<String, Object?> json) fromJson,
  ) {
    return (Object? body) => fromJson(_asMap(body));
  }

  /// A bare JSON array, e.g. `GET /api/v1/sessions/{id}/laps`.
  static ResponseDecoder<List<T>> list<T>(
    T Function(Map<String, Object?> json) fromJson,
  ) {
    return (Object? body) {
      if (body is! List<Object?>) {
        throw FormatException('Expected a JSON array, got ${body.runtimeType}');
      }
      return body.map((Object? item) => fromJson(_asMap(item))).toList();
    };
  }

  /// An array nested under a key, e.g. `{"tracks": [...]}`.
  static ResponseDecoder<List<T>> listAt<T>(
    String key,
    T Function(Map<String, Object?> json) fromJson,
  ) {
    return (Object? body) {
      final Object? nested = _asMap(body)[key];
      if (nested == null) return <T>[];
      return list<T>(fromJson)(nested);
    };
  }

  static Map<String, Object?> _asMap(Object? body) {
    if (body is Map<String, Object?>) return body;
    if (body is Map<Object?, Object?>) {
      return body.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
    }
    throw FormatException('Expected a JSON object, got ${body.runtimeType}');
  }
}
