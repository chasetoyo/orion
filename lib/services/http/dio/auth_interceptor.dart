import 'package:dio/dio.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../auth_token_provider.dart';

/// Attaches the bearer token and recovers from a single expired-token 401.
///
/// Perseus verifies the Firebase ID token on every protected route, and those
/// tokens are short-lived. Rather than tracking expiry, we let a request fail
/// once, force a refresh, and replay it. A second 401 means the session is
/// genuinely gone, and [AuthTokenProvider.onAuthenticationLost] hands control
/// back to the auth flow.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required Dio dio, required AuthTokenProvider tokenProvider})
    : _dio = dio,
      _tokenProvider = tokenProvider;

  /// `Options.extra` key marking a request as needing a token. Set by
  /// `DioHttpService`; absent means authenticated, matching the API's default.
  static const String authenticatedFlag = 'orion.authenticated';

  /// `Options.extra` key marking a request as already retried once.
  static const String _retriedFlag = 'orion.retried';

  static const String _header = 'Authorization';
  static const String _scheme = 'Bearer ';

  final Dio _dio;
  final AuthTokenProvider _tokenProvider;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // A replayed request already carries the freshly refreshed token. Asking
    // for another one here would cost a round trip and could overwrite it with
    // a cached, still-stale value.
    if (!_requiresAuth(options) || options.extra[_retriedFlag] == true) {
      handler.next(options);
      return;
    }
    switch (await _tokenProvider.token()) {
      case Err<String?>(:final AppFailure failure):
        handler.reject(_unreachable(options, failure));
      case Ok<String?>(:final String? value):
        if (value != null) options.headers[_header] = '$_scheme$value';
        handler.next(options);
    }
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    // `validateStatus` lets non-2xx through as a normal response, so this is
    // the path a 401 usually takes.
    try {
      final Response<dynamic>? retried = await _retryWithFreshToken(response);
      handler.next(retried ?? response);
    } on DioException catch (error) {
      handler.reject(error);
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // A 401 can still arrive as an error — a caller overriding `validateStatus`,
    // or a Dio version change. Same recovery, so the retry doesn't depend on
    // which path the response took.
    try {
      final Response<dynamic>? retried = await _retryWithFreshToken(
        err.response,
      );
      if (retried != null) {
        handler.resolve(retried);
        return;
      }
      handler.next(err);
    } on DioException catch (error) {
      handler.reject(error);
    }
  }

  /// Refreshes the token and replays [response]'s request once.
  ///
  /// Returns the replayed response, or null when this isn't a recoverable 401
  /// (wrong status, unauthenticated request, or already retried once). Throws
  /// a [DioException] when the connection went before the retry was answered:
  /// passing on the 401 would call that a rejected account.
  Future<Response<dynamic>?> _retryWithFreshToken(
    Response<dynamic>? response,
  ) async {
    if (response == null || response.statusCode != 401) return null;

    final RequestOptions options = response.requestOptions;
    if (!_requiresAuth(options) || options.extra[_retriedFlag] == true) {
      return null;
    }

    final String? token = switch (await _tokenProvider.token(
      forceRefresh: true,
    )) {
      Ok<String?>(:final String? value) => value,
      Err<String?>(:final AppFailure failure) => throw _unreachable(
        options,
        failure,
      ),
    };
    // No token to retry with. The provider has already signed out if the
    // session is dead.
    if (token == null) return null;

    try {
      final Response<dynamic> retried = await _dio.fetch<dynamic>(
        options
          ..headers[_header] = '$_scheme$token'
          ..extra[_retriedFlag] = true,
      );
      // A fresh token that is still rejected means the account itself is gone
      // or disabled — nothing left to recover.
      if (retried.statusCode == 401) {
        await _tokenProvider.onAuthenticationLost();
      }
      return retried;
    } on DioException catch (error) {
      if (error.response == null) rethrow;
      return error.response;
    }
  }

  DioException _unreachable(RequestOptions options, AppFailure failure) =>
      DioException(requestOptions: options, error: failure);

  bool _requiresAuth(RequestOptions options) =>
      options.extra[authenticatedFlag] != false;
}
