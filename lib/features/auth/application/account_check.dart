import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/http/http_providers.dart';

/// Whether Perseus lets this account into the app: `GET /users/me`, asked once
/// per launch and sign-in, before anything else calls the backend.
///
/// A rejection signs out. No answer at all, or a server that is failing, does
/// not: the app has to open at a paddock with no signal, and within
/// [AppConfig.longestWait].
final AutoDisposeFutureProvider<bool> accountCheckProvider =
    FutureProvider.autoDispose<bool>((Ref ref) async {
      final String? userId = ref.watch(
        currentUserProvider.select(
          (AuthUser? user) =>
              user != null && user.isEmailVerified ? user.id : null,
        ),
      );
      if (userId == null) return true;

      final Result<ApiUser> result = await ref
          .read(accountApiProvider)
          .currentUser()
          .timeout(
            AppConfig.longestWait,
            onTimeout: () => const Err<ApiUser>(TimeoutFailure()),
          );
      final bool rejected = switch (result) {
        Err<ApiUser>(failure: ServerFailure(:final int statusCode)) =>
          statusCode < 500,
        Err<ApiUser>(
          failure: UnauthorizedFailure() ||
              ForbiddenFailure() ||
              NotFoundFailure(),
        ) =>
          true,
        _ => false,
      };
      if (rejected) {
        await ref.read(authTokenProvider).onAuthenticationLost();
        return false;
      }
      return true;
    }, name: 'accountCheck');
