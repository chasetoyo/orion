import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/sharing_api.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';

/// How many follow this driver, how many they follow, and how many requests are
/// waiting.
///
/// Watched by `HomeShell`, so a request that came in while the app was away
/// shows as soon as it is back. There are no push notifications for one.
class SocialCountsController extends AutoDisposeAsyncNotifier<ApiSocialCounts> {
  final ManualRefreshThrottle _throttle = ManualRefreshThrottle(
    cooldown: const Duration(seconds: 30),
  );
  bool _disposed = false;

  @override
  Future<ApiSocialCounts> build() async {
    _disposed = false;
    final String? account = ref.watch(
      currentUserProvider.select((AuthUser? user) => user?.id),
    );
    final AppLifecycleListener lifecycle = AppLifecycleListener(
      onResume: () {
        if (_throttle.admit(DateTime.now())) unawaited(refresh());
      },
    );
    ref.onDispose(() {
      _disposed = true;
      lifecycle.dispose();
    });
    if (account == null) return const ApiSocialCounts();
    return switch (await ref.read(sharingApiProvider).counts()) {
      Ok<ApiSocialCounts>(:final ApiSocialCounts value) => value,
      Err<ApiSocialCounts>(:final AppFailure failure) => throw failure,
    };
  }

  /// Asks again, keeping what is known if that fails.
  Future<void> refresh() async {
    if (ref.read(currentUserProvider) == null) return;
    final Result<ApiSocialCounts> result = await ref
        .read(sharingApiProvider)
        .counts();
    if (_disposed) return;
    if (result case Ok<ApiSocialCounts>(
      :final ApiSocialCounts value,
    ) when state.valueOrNull != value) {
      state = AsyncData<ApiSocialCounts>(value);
    }
  }
}

final AutoDisposeAsyncNotifierProvider<SocialCountsController, ApiSocialCounts>
socialCountsProvider =
    AsyncNotifierProvider.autoDispose<SocialCountsController, ApiSocialCounts>(
      SocialCountsController.new,
      name: 'socialCounts',
    );

/// How many follow requests are waiting. Zero until known.
final AutoDisposeProvider<int> waitingRequestsProvider =
    Provider.autoDispose<int>(
      (Ref ref) => ref.watch(socialCountsProvider).valueOrNull?.requests ?? 0,
      name: 'waitingRequests',
    );
