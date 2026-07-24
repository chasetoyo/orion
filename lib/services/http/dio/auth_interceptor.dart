import 'package:dio/dio.dart';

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
  static const String authenticatedFlag = 'raceline.authenticated';

  /// `Options.extra` key marking a request as already retried once.
  static const String _retriedFlag = 'raceline.retried';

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
    final String? token = await _tokenProvider.token();
    if (token != null) {
      options.headers[_header] = '$_scheme$token';
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    // `validateStatus` lets non-2xx through as a normal response, so the 401
    // retry is handled here rather than in onError.
    final RequestOptions options = response.requestOptions;
    if (response.statusCode != 401 ||
        !_requiresAuth(options) ||
        options.extra[_retriedFlag] == true) {
      handler.next(response);
      return;
    }

    final String? token = await _tokenProvider.token(forceRefresh: true);
    if (token == null) {
      await _tokenProvider.onAuthenticationLost();
      handler.next(response);
      return;
    }

    try {
      final Response<dynamic> retried = await _dio.fetch<dynamic>(
        options
          ..headers[_header] = '$_scheme$token'
          ..extra[_retriedFlag] = true,
      );
      if (retried.statusCode == 401) {
        await _tokenProvider.onAuthenticationLost();
      }
      handler.resolve(retried);
    } on DioException catch (error) {
      handler.next(error.response ?? response);
    }
  }

  bool _requiresAuth(RequestOptions options) =>
      options.extra[authenticatedFlag] != false;
}
