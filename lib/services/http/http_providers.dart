import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../auth/auth_providers.dart';
import '../auth/auth_token_provider_adapter.dart';
import 'auth_token_provider.dart';
import 'dio/dio_http_service.dart';
import 'http_service.dart';

/// Build-time configuration. Overridden in `bootstrap.dart` with the values
/// read from `--dart-define`, and in tests with fixtures.
final Provider<AppConfig> appConfigProvider = Provider<AppConfig>(
  (Ref ref) => AppConfig.fromEnvironment(),
  name: 'appConfig',
);

/// Feeds bearer tokens to the transport without it knowing where they come from.
final Provider<AuthTokenProvider> authTokenProvider =
    Provider<AuthTokenProvider>((Ref ref) {
      return AuthTokenProviderAdapter(ref.watch(authServiceProvider));
    }, name: 'authTokenProvider');

/// **The swap point.** Features depend on [HttpService]; only this line knows
/// the client is Dio.
final Provider<HttpService> httpServiceProvider = Provider<HttpService>((
  Ref ref,
) {
  final HttpService service = DioHttpService.create(
    config: ref.watch(appConfigProvider),
    tokenProvider: ref.watch(authTokenProvider),
  );
  ref.onDispose(service.close);
  return service;
}, name: 'httpService');
