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
/// A rejection signs out. No answer at all does not: the app has to open at a
/// paddock with no signal, and within [AppConfig.longestWait].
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
      // Only the failures that carry an HTTP status.
      if (result case Err<ApiUser>(
        failure: UnauthorizedFailure() || NotFoundFailure() || ServerFailure(),
      )) {
        await ref.read(authTokenProvider).onAuthenticationLost();
        return false;
      }
      return true;
    }, name: 'accountCheck');
