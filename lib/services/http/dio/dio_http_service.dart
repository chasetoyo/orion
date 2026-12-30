import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:isolate';
import 'dart:typed_data';

// Dio ships its own `ResponseDecoder`; ours is the one this app is written
// against, so theirs is hidden rather than aliased at every use site.
import 'package:dio/dio.dart' hide ResponseDecoder;

import '../../../core/config/app_config.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../auth_token_provider.dart';
import '../http_service.dart';
import 'auth_interceptor.dart';

/// Dio implementation of [HttpService].
///
/// This file and `auth_interceptor.dart` are the only places allowed to import
/// `package:dio`. Everything Dio-shaped — options, exceptions, interceptors —
/// is converted here into the app's own [Result]/[AppFailure] vocabulary.
class DioHttpService implements HttpService {
  DioHttpService(this._dio);

  factory DioHttpService.create({
    required AppConfig config,
    required AuthTokenProvider tokenProvider,
    List<Interceptor> extraInterceptors = const <Interceptor>[],
  }) {
    return DioHttpService(
      buildClient(
        config: config,
        tokenProvider: tokenProvider,
        extraInterceptors: extraInterceptors,
      ),
    );
  }

  /// Builds the configured client.
  ///
  /// Separate from [DioHttpService.create] so tests can take the same
  /// interceptor stack and swap in a scripted [HttpClientAdapter], rather than
  /// the service carrying a test-only seam.
  static Dio buildClient({
    required AppConfig config,
    required AuthTokenProvider tokenProvider,
    List<Interceptor> extraInterceptors = const <Interceptor>[],
  }) {
    final Dio dio = Dio(
      BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: config.connectTimeout,
        receiveTimeout: config.receiveTimeout,
        sendTimeout: config.receiveTimeout,
        headers: const <String, String>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        // Non-2xx is handled by our own mapping, not by Dio throwing early.
        validateStatus: (int? status) => status != null && status < 500,
      ),
    );
    dio.interceptors.addAll(<Interceptor>[
      AuthInterceptor(dio: dio, tokenProvider: tokenProvider),
      ...extraInterceptors,
    ]);
    return dio;
  }

  final Dio _dio;

  @override
  Future<Result<T>> get<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) {
    return _send<T>(
      method: 'GET',
      path: path,
      query: query,
      decode: decode,
      authenticated: authenticated,
      timeout: timeout,
    );
  }

  @override
  Future<Result<Uint8List>> getBytes(String path, {Duration? timeout}) {
    return _send<Uint8List>(
      method: 'GET',
      path: path,
      decode: (Object? body) => body is Uint8List
          ? body
          : throw FormatException('Expected bytes, got ${body.runtimeType}'),
      authenticated: true,
      timeout: timeout,
      responseType: ResponseType.bytes,
    );
  }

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
  }) {
    return _send<T>(
      method: 'POST',
      path: path,
      body: body,
      query: query,
      decode: decode,
      authenticated: authenticated,
      timeout: timeout,
      contentType: contentType,
      onSendProgress: onSendProgress,
      gzipBody: gzipBody,
    );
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
  }) {
    return _send<T>(
      method: 'PUT',
      path: path,
      body: body,
      query: query,
      decode: decode,
      authenticated: authenticated,
      timeout: timeout,
      contentType: contentType,
    );
  }

  @override
  Future<Result<T>> delete<T>(
    String path, {
    required ResponseDecoder<T> decode,
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) {
    return _send<T>(
      method: 'DELETE',
      path: path,
      body: body,
      query: query,
      decode: decode,
      authenticated: authenticated,
    );
  }

  @override
  void close() => _dio.close(force: true);

  Future<Result<T>> _send<T>({
    required String method,
    required String path,
    required ResponseDecoder<T> decode,
    required bool authenticated,
    Object? body,
    Map<String, Object?>? query,
    Duration? timeout,
    String? contentType,
    ResponseType? responseType,
    SendProgress? onSendProgress,
    bool gzipBody = false,
  }) async {
    try {
      final Response<Object?> response = await _dio.request<Object?>(
        path,
        data: gzipBody ? await _gzipJson(body) : body,
        queryParameters: _pruneNulls(query),
        onSendProgress: onSendProgress,
        options: Options(
          method: method,
          // Null keeps the client's JSON default. A raw CSV body needs its own.
          contentType: contentType,
          responseType: responseType,
          headers: gzipBody
              ? const <String, String>{'Content-Encoding': 'gzip'}
              : null,
          // Null leaves the client's configured timeouts alone. Both are
          // widened together: a large upload needs time to go out as well as
          // time for the answer to come back.
          sendTimeout: timeout,
          receiveTimeout: timeout,
          extra: <String, Object?>{
            AuthInterceptor.authenticatedFlag: authenticated,
          },
        ),
      );

      final int status = response.statusCode ?? 0;
      if (status >= 200 && status < 300) {
        return Ok<T>(decode(response.data));
      }
      return Err<T>(_failureForStatus(status, response.data));
    } on DioException catch (error, stackTrace) {
      return Err<T>(_failureForDioException(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      // The endpoint answered, but not with the shape we expected.
      return Err<T>(
        ServerFailure(
          statusCode: 200,
          serverMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } catch (error, stackTrace) {
      return Err<T>(UnknownFailure(cause: error, stackTrace: stackTrace));
    }
  }

  /// Off the UI thread: a session is thousands of rows to encode and pack.
  static Future<Uint8List> _gzipJson(Object? body) => Isolate.run(
    () => Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(body)))),
  );

  AppFailure _failureForStatus(int status, Object? body) {
    final String? message = _serverMessage(body);
    return switch (status) {
      401 => UnauthorizedFailure(cause: message),
      403 => ForbiddenFailure(cause: message),
      404 => NotFoundFailure(cause: message),
      _ => ServerFailure(statusCode: status, serverMessage: message),
    };
  }

  AppFailure _failureForDioException(
    DioException error,
    StackTrace stackTrace,
  ) {
    // `AuthInterceptor` fails a request whose token couldn't be fetched.
    if (error.error case final AppFailure failure) return failure;
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => TimeoutFailure(
        cause: error,
        stackTrace: stackTrace,
      ),
      DioExceptionType.connectionError || DioExceptionType.cancel =>
        NetworkFailure(cause: error, stackTrace: stackTrace),
      DioExceptionType.badCertificate => NetworkFailure(
        cause: error,
        stackTrace: stackTrace,
      ),
      DioExceptionType.badResponse => _failureForStatus(
        error.response?.statusCode ?? 0,
        error.response?.data,
      ),
      // `unknown` covers response-parsing problems as well as socket errors,
      // and new members have been added to this enum before — hence the
      // catch-all rather than an exhaustive list.
      _ =>
        error.error is FormatException
            ? ServerFailure(
                statusCode: error.response?.statusCode ?? 0,
                cause: error,
                stackTrace: stackTrace,
              )
            : NetworkFailure(cause: error, stackTrace: stackTrace),
    };
  }

  /// Perseus reports problems as `{"error": "..."}` (`model.ErrorResponse`).
  String? _serverMessage(Object? body) {
    if (body is Map && body['error'] is String) return body['error'] as String;
    if (body is String && body.isNotEmpty) return body;
    return null;
  }

  Map<String, Object?>? _pruneNulls(Map<String, Object?>? query) {
    if (query == null) return null;
    final Map<String, Object?> pruned = <String, Object?>{
      for (final MapEntry<String, Object?> entry in query.entries)
        if (entry.value != null) entry.key: entry.value,
    };
    return pruned.isEmpty ? null : pruned;
  }
}
