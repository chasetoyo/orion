import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';

/// The backend record for the signed-in identity.
///
/// Rebuilds whenever the auth state changes, so signing out clears it and
/// signing in as someone else refetches. The [AppFailure] is rethrown so the
/// UI can render it through `AsyncValue.error` and describe it with the
/// localized message.
final AutoDisposeFutureProvider<ApiUser> backendUserProvider =
    FutureProvider.autoDispose<ApiUser>((Ref ref) async {
      // Establishes the dependency: a new token means a new fetch.
      ref.watch(authStateProvider);

      final AccountApi api = ref.watch(accountApiProvider);
      final Result<ApiUser> result = await api.currentUser();
      return switch (result) {
        Ok<ApiUser>(:final ApiUser value) => value,
        Err<ApiUser>(:final AppFailure failure) => throw failure,
      };
    }, name: 'backendUser');
