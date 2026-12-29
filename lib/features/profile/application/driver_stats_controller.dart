import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_driver_stats.dart';
import '../../../services/auth/auth_providers.dart';
import '../../sessions/application/session_sync_controller.dart';
import 'profile_cache.dart';

/// The driver's all-time totals: the saved ones at once, then the server's.
///
/// Auto-disposed and never pinned, unlike the profile beside it. A name rarely
/// changes, but these move with every session, so each visit asks again.
class DriverStatsController extends AutoDisposeAsyncNotifier<ApiDriverStats> {
  /// How soon to ask again while the server says the totals are changing.
  static const Duration retryInterval = Duration(seconds: 5);

  /// A minute of asking. After that the next visit picks the change up.
  static const int _maxRetries = 12;

  Timer? _timer;
  int _retries = 0;

  /// Bumped by every build and by disposal, so an answer that arrives late can
  /// tell that nobody wants it.
  int _generation = 0;

  @override
  FutureOr<ApiDriverStats> build() {
    final int generation = ++_generation;
    _retries = 0;
    ref.onDispose(() {
      _generation++;
      _timer?.cancel();
    });

    final String? userId = ref.watch(currentUserProvider)?.id;
    if (userId == null) throw const UnauthorizedFailure();
    // A sync that changed the sessions changed these too.
    ref.listen<int>(
      sessionDataVersionProvider,
      (int? _, int _) => unawaited(refresh()),
    );

    final ApiDriverStats? saved = ref
        .read(profileCacheProvider)
        .readStats(userId);
    if (saved == null) return _fetch(userId, generation);
    unawaited(_refresh(userId, generation));
    return saved;
  }

  /// Asks again, keeping the totals on show if that fails.
  Future<AppFailure?> refresh() async {
    final String? userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return const UnauthorizedFailure();
    _retries = 0;
    return _refresh(userId, _generation);
  }

  Future<AppFailure?> _refresh(String userId, int generation) async {
    try {
      final ApiDriverStats stats = await _fetch(userId, generation);
      if (generation != _generation) return null;
      // An unchanged answer must not rebuild the screen on every retry.
      if (state.valueOrNull != stats) state = AsyncData<ApiDriverStats>(stats);
      return null;
    } on AppFailure catch (failure) {
      return failure;
    }
  }

  Future<ApiDriverStats> _fetch(String userId, int generation) async {
    final Result<ApiDriverStats> result = await ref
        .read(accountApiProvider)
        .driverStats();
    final ApiDriverStats stats = switch (result) {
      Ok<ApiDriverStats>(:final ApiDriverStats value) => value,
      Err<ApiDriverStats>(:final AppFailure failure) => throw failure,
    };
    if (generation != _generation) return stats;

    _timer?.cancel();
    if (stats.updating && _retries < _maxRetries) {
      _timer = Timer(retryInterval, () {
        _retries++;
        unawaited(_refresh(userId, generation));
      });
    }
    await ref
        .read(profileCacheProvider)
        .writeStats(firebaseAuthId: userId, stats: stats);
    return stats;
  }
}

final AutoDisposeAsyncNotifierProvider<DriverStatsController, ApiDriverStats>
driverStatsProvider =
    AutoDisposeAsyncNotifierProvider<DriverStatsController, ApiDriverStats>(
      DriverStatsController.new,
      name: 'driverStats',
    );
