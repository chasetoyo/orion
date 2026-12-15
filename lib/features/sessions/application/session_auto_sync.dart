import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/auth/auth_providers.dart';
import 'session_sync_controller.dart';

/// Syncs the session catalog when the app starts and every time it returns to
/// the foreground, so a session deleted — or re-scored because one was — on
/// another signed-in device does not linger here until someone pulls to
/// refresh.
///
/// Watched by `HomeShell`, which ties it to the signed-in frame: it cannot run
/// without a token, and is disposed on sign-out.
class SessionAutoSync extends AutoDisposeNotifier<void>
    with WidgetsBindingObserver {
  /// Spaces automatic syncs: flicking between apps in the paddock should not
  /// be a request every time.
  static const Duration cooldown = Duration(seconds: 30);

  final ManualRefreshThrottle _throttle = ManualRefreshThrottle(
    cooldown: cooldown,
  );

  @override
  void build() {
    final WidgetsBinding binding = WidgetsBinding.instance..addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    // After this build, not during it: the sync updates its own state, and a
    // provider may not modify another while it is being built.
    scheduleMicrotask(() => unawaited(_sync()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_sync());
  }

  Future<void> _sync() async {
    if (ref.read(currentUserProvider) == null) return;
    if (!_throttle.admit(DateTime.now())) return;
    await ref.read(sessionSyncControllerProvider.notifier).sync();
  }
}

final AutoDisposeNotifierProvider<SessionAutoSync, void>
sessionAutoSyncProvider = AutoDisposeNotifierProvider<SessionAutoSync, void>(
  SessionAutoSync.new,
  name: 'sessionAutoSync',
);
