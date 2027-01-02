import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/sharing_api.dart';
import '../../../services/database/database_providers.dart';

/// What is changing about who can open one of this driver's own sessions.
@immutable
class SessionAccessState {
  const SessionAccessState({this.choosing, this.busyDriver, this.failure});

  /// The choice on its way to the server.
  final SessionVisibility? choosing;

  /// The driver being added or taken off.
  final String? busyDriver;

  final AppFailure? failure;

  bool get isBusy => choosing != null || busyDriver != null;
}

/// Changes who can open one of this driver's own sessions.
class SessionAccessController
    extends AutoDisposeFamilyNotifier<SessionAccessState, String> {
  SharingApi get _api => ref.read(sharingApiProvider);

  @override
  SessionAccessState build(String arg) => const SessionAccessState();

  Future<void> setVisibility(SessionVisibility visibility) => _run(
    SessionAccessState(choosing: visibility),
    () => _api.setVisibility(arg, visibility),
    (ApiSession session) =>
        ref.read(sessionStoreProvider).upsertSessions(<ApiSession>[session]),
  );

  Future<void> share(String driverId) => _run(
    SessionAccessState(busyDriver: driverId),
    () => _api.share(arg, driverId),
    _adopt,
  );

  Future<void> unshare(String driverId) => _run(
    SessionAccessState(busyDriver: driverId),
    () => _api.unshare(arg, driverId),
    _adopt,
  );

  Future<void> _adopt(List<ApiDriver> drivers) async =>
      ref.read(sessionSharesProvider(arg).notifier).adopt(drivers);

  Future<void> _run<T>(
    SessionAccessState busy,
    Future<Result<T>> Function() request,
    Future<void> Function(T value) onDone,
  ) async {
    if (state.isBusy) return;
    // Held to the end, so leaving the screen doesn't lose the answer.
    final KeepAliveLink link = ref.keepAlive();
    state = busy;
    try {
      switch (await request()) {
        case Ok<T>(:final T value):
          await onDone(value);
          state = const SessionAccessState();
        case Err<T>(:final AppFailure failure):
          state = SessionAccessState(failure: failure);
      }
    } finally {
      link.close();
    }
  }
}

final AutoDisposeNotifierProviderFamily<
  SessionAccessController,
  SessionAccessState,
  String
>
sessionAccessProvider = NotifierProvider.autoDispose
    .family<SessionAccessController, SessionAccessState, String>(
      SessionAccessController.new,
      name: 'sessionAccess',
    );

/// Who one of this driver's own sessions was shared with by name.
class SessionSharesController
    extends AutoDisposeFamilyAsyncNotifier<List<ApiDriver>, String> {
  @override
  Future<List<ApiDriver>> build(String arg) async =>
      switch (await ref.read(sharingApiProvider).sharedWith(arg)) {
        Ok<List<ApiDriver>>(:final List<ApiDriver> value) => value,
        Err<List<ApiDriver>>(:final AppFailure failure) => throw failure,
      };

  void adopt(List<ApiDriver> drivers) =>
      state = AsyncData<List<ApiDriver>>(drivers);
}

final AutoDisposeAsyncNotifierProviderFamily<
  SessionSharesController,
  List<ApiDriver>,
  String
>
sessionSharesProvider = AsyncNotifierProvider.autoDispose
    .family<SessionSharesController, List<ApiDriver>, String>(
      SessionSharesController.new,
      name: 'sessionShares',
    );
