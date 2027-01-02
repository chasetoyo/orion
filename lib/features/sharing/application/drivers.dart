import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/sharing_api.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import 'driver_lists.dart';
import 'driver_search.dart';
import 'shared_session_lists.dart';
import 'social_counts.dart';

/// The last thing the server said about each driver seen since sign-in.
///
/// The same driver can be on several screens at once: in a search, a list of
/// followers, and their own page. Following them from one has to show on all.
class Drivers extends Notifier<Map<String, ApiDriver>> {
  @override
  Map<String, ApiDriver> build() {
    ref.watch(currentUserProvider.select((AuthUser? user) => user?.id));
    return const <String, ApiDriver>{};
  }

  void adopt(List<ApiDriver> drivers) {
    final Map<String, ApiDriver> changed = <String, ApiDriver>{
      for (final ApiDriver driver in drivers)
        if (state[driver.id] != driver) driver.id: driver,
    };
    if (changed.isNotEmpty) {
      state = <String, ApiDriver>{...state, ...changed};
    }
  }
}

final NotifierProvider<Drivers, Map<String, ApiDriver>> driversProvider =
    NotifierProvider<Drivers, Map<String, ApiDriver>>(
      Drivers.new,
      name: 'drivers',
    );

/// A driver's page. A [NotFoundFailure] is a driver who isn't there for this
/// one: no such account, a deleted one, or a block. The server doesn't say
/// which, and the page doesn't guess.
final AutoDisposeFutureProviderFamily<ApiDriverProfile, String>
driverProfileProvider = FutureProvider.autoDispose
    .family<ApiDriverProfile, String>((Ref ref, String driverId) async {
      final Result<ApiDriverProfile> result = await ref
          .watch(sharingApiProvider)
          .driver(driverId);
      switch (result) {
        case Ok<ApiDriverProfile>(:final ApiDriverProfile value):
          ref.read(driversProvider.notifier).adopt(<ApiDriver>[value.driver]);
          return value;
        case Err<ApiDriverProfile>(:final AppFailure failure):
          throw failure;
      }
    }, name: 'driverProfile');

/// A driver's photo, kept in memory for as long as it is on screen. Null for a
/// driver with none, or one this driver may not see.
final AutoDisposeFutureProviderFamily<
  Uint8List?,
  ({String driverId, String? url})
>
driverPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List?, ({String driverId, String? url})>((
      Ref ref,
      ({String driverId, String? url}) photo,
    ) async {
      if (photo.url == null) return null;
      final Result<Uint8List> result = await ref
          .watch(sharingApiProvider)
          .photo(photo.driverId);
      // The initials stand in for a photo that didn't come.
      return result.valueOrNull;
    }, name: 'driverPhoto');

/// What is under way with one driver, and why the last try failed.
@immutable
class DriverActionState {
  const DriverActionState({this.isBusy = false, this.failure});

  final bool isBusy;
  final AppFailure? failure;
}

/// Everything this driver can do about another.
///
/// Each answers whether it worked, and brings every list and count that shows
/// the result up to date.
class DriverActions
    extends AutoDisposeFamilyNotifier<DriverActionState, String> {
  SharingApi get _api => ref.read(sharingApiProvider);

  @override
  DriverActionState build(String arg) => const DriverActionState();

  Future<bool> follow() => _run(() => _api.follow(arg), _adopt);

  /// Also takes back a request.
  Future<bool> unfollow() => _run(() => _api.unfollow(arg), _adopt);

  Future<bool> accept() => _run(() => _api.acceptRequest(arg), (ApiDriver it) {
    _adopt(it);
    _leaveList(DriverListKind.requests);
  });

  Future<bool> decline() => _run(
    () => _api.declineRequest(arg),
    (void _) => _leaveList(DriverListKind.requests),
  );

  Future<bool> removeFollower() => _run(
    () => _api.removeFollower(arg),
    (void _) => _leaveList(DriverListKind.followers),
  );

  Future<bool> block() => _run(() => _api.block(arg), (void _) {
    DriverListKind.values.forEach(_leaveList);
    // It ended everything the two had shared.
    ref
      ..invalidate(sharedSessionListProvider)
      ..invalidate(driverSearchProvider);
  });

  Future<bool> unblock() => _run(
    () => _api.unblock(arg),
    (void _) => _leaveList(DriverListKind.blocked),
  );

  void _adopt(ApiDriver driver) {
    ref.read(driversProvider.notifier).adopt(<ApiDriver>[driver]);
    // Which sessions there are to see goes with it.
    ref.invalidate(sharedSessionListProvider);
  }

  void _leaveList(DriverListKind kind) {
    final ProviderBase<Object?> list = driverListProvider(kind);
    if (ref.exists(list)) {
      ref.read(driverListProvider(kind).notifier).remove(arg);
    }
  }

  Future<bool> _run<T>(
    Future<Result<T>> Function() request,
    void Function(T value) onDone,
  ) async {
    if (state.isBusy) return false;
    // Held until it is over: the row it was tapped on may scroll away.
    final KeepAliveLink link = ref.keepAlive();
    state = const DriverActionState(isBusy: true);
    try {
      switch (await request()) {
        case Ok<T>(:final T value):
          onDone(value);
          ref
            ..invalidate(driverProfileProvider(arg))
            ..invalidate(socialCountsProvider);
          state = const DriverActionState();
          return true;
        case Err<T>(:final AppFailure failure):
          state = DriverActionState(failure: failure);
          // Gone, or blocked, since they were listed.
          if (failure is NotFoundFailure) {
            ref.invalidate(driverProfileProvider(arg));
          }
          return false;
      }
    } finally {
      link.close();
    }
  }
}

final AutoDisposeNotifierProviderFamily<
  DriverActions,
  DriverActionState,
  String
>
driverActionsProvider = NotifierProvider.autoDispose
    .family<DriverActions, DriverActionState, String>(
      DriverActions.new,
      name: 'driverActions',
    );
