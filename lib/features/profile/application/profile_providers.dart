import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/sync/manual_refresh_throttle.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/media/profile_photo_store.dart';
import 'profile_cache.dart';

/// The backend record for the signed-in identity.
///
/// Rebuilds when the signed-in identity changes, so signing out clears it and
/// signing in as someone else reloads. The [AppFailure] is surfaced as an
/// `AsyncError` so the UI can describe it with the localized message.
///
/// **Cache first, network second.** [ProfileCache] answers synchronously when
/// it has this identity's record, and the fetch that follows is a correction
/// rather than the source — a driver launching the app in a garage with no
/// signal gets their name, not a spinner and then an error. Only a first
/// launch on a handset actually waits for the network.
class BackendUserController extends AutoDisposeAsyncNotifier<ApiUser> {
  /// Bumped by every build, so a request still in flight from the previous one
  /// can tell that its answer is no longer wanted. A rebuild here means the
  /// identity changed, and the old account's record must never land on the new
  /// account's state — see [_stale].
  int _generation = 0;
  bool _disposed = false;

  @override
  FutureOr<ApiUser> build() {
    _disposed = false;
    final int generation = ++_generation;
    // `currentUserProvider`, not `authStateProvider`: the latter starts as
    // AsyncLoading and then flips to AsyncData, which would rebuild this and
    // fire a second identical request on every launch. The former reports the
    // service's cached user during that window, so the value is stable and
    // only a genuinely different account rebuilds.
    final AuthUser? user = ref.watch(currentUserProvider);
    if (user == null) throw const UnauthorizedFailure();

    ref.onDispose(() => _disposed = true);

    final ApiUser? cached = ref.watch(profileCacheProvider).readUser(user.id);
    if (cached == null) return _fetch(generation);

    _pin(ref);
    // Not awaited, and its failure is not this build's problem: the value
    // being returned is already good enough to render.
    unawaited(refresh());
    return cached;
  }

  /// Whether an answer that started in [generation] still belongs to this
  /// provider's current life.
  bool _stale(int generation) => _disposed || generation != _generation;

  /// Refetches `GET /users/me`, keeping what is already known if it fails.
  ///
  /// Returns the failure rather than throwing it. A refresh that fails behind
  /// a value the driver is already looking at is not an error state — it is a
  /// value that stayed where it was — so the caller decides whether it is
  /// worth mentioning.
  Future<AppFailure?> refresh() async {
    final int generation = _generation;
    try {
      final ApiUser user = await _fetch(generation);
      if (_stale(generation)) return null;
      // Compared before writing, not left to Riverpod: an `AsyncData` carries
      // more than its value, so re-assigning an equal record still notifies —
      // and a notification here rebuilds the profile below, which fetches
      // again. Almost every refresh finds nothing changed, so that is the
      // common case, not the corner one.
      if (!state.hasValue || state.requireValue != user) {
        state = AsyncData<ApiUser>(user);
      }
      return null;
    } on AppFailure catch (failure) {
      return failure;
    }
  }

  /// One round trip, throwing on failure — the shape `build` wants when there
  /// is no cached value to fall back on.
  Future<ApiUser> _fetch(int generation) async {
    final String? firebaseAuthId = ref.read(currentUserProvider)?.id;
    if (firebaseAuthId == null) throw const UnauthorizedFailure();

    final Result<ApiUser> result = await ref
        .read(accountApiProvider)
        .currentUser();
    final ApiUser user = switch (result) {
      Ok<ApiUser>(:final ApiUser value) => value,
      Err<ApiUser>(:final AppFailure failure) => throw failure,
    };

    // The account can change under a long await — a sign-out and a sign-in is
    // two frames — and the answer to the old identity's request must not be
    // stored against the new one.
    if (_stale(generation) ||
        ref.read(currentUserProvider)?.id != firebaseAuthId) {
      throw const UnauthorizedFailure();
    }
    await ref.read(profileCacheProvider).writeUser(user);
    if (!_stale(generation)) _pin(ref);
    return user;
  }
}

/// Holds a provider against auto-disposal.
///
/// The identity chain is watched by screens that come and go — Settings, the
/// profile screen — so without this it is torn down the moment the last one
/// closes and rebuilt from nothing the next time one opens. The cache means
/// that is no longer a blank header, but it is still two needless round trips.
///
/// **Only successes pin.** A failure left cached would strand a driver who
/// opened Settings with no signal on an error until they restarted the app.
///
/// Pinning does not outlive the account: every provider here watches
/// [currentUserProvider], and a changed identity rebuilds them regardless.
void _pin(Ref ref) => ref.keepAlive();

final AutoDisposeAsyncNotifierProvider<BackendUserController, ApiUser>
backendUserProvider =
    AutoDisposeAsyncNotifierProvider<BackendUserController, ApiUser>(
      BackendUserController.new,
      name: 'backendUser',
    );

/// The signed-in user's profile, or **null when they haven't created one**.
///
/// A 404 from `GET /api/v1/profiles/{user_id}` is not an error here — it is the
/// normal state of a brand-new account, and the screen turns it into an
/// invitation to set one up. Every other failure surfaces, but only while
/// there is nothing cached to show instead; see [refresh].
class ProfileController extends AutoDisposeAsyncNotifier<ApiProfile?> {
  /// See [BackendUserController._generation] — same job, same reason.
  int _generation = 0;
  bool _disposed = false;

  @override
  FutureOr<ApiProfile?> build() {
    _disposed = false;
    final int generation = ++_generation;
    ref.onDispose(() => _disposed = true);

    // Both watched up front: the value when there is one, the future to follow
    // when there isn't. Watching after an await would tie the subscription to
    // whatever turn it resolved on.
    final AsyncValue<ApiUser> userAsync = ref.watch(backendUserProvider);
    final Future<ApiUser> userFuture = ref.watch(backendUserProvider.future);

    final ApiUser? user = userAsync.valueOrNull;
    return user == null
        ? userFuture.then((ApiUser it) => _load(it, generation))
        : _load(user, generation);
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  /// Replaces the profile with one the app just wrote.
  ///
  /// The editor has the saved record in hand, so re-reading it over the
  /// network would be a round trip to be told what it already knows — and on
  /// a bad connection it is a round trip that fails, dropping the driver back
  /// to the profile they just edited.
  Future<void> adopt(ApiProfile profile) async {
    await ref
        .read(profileCacheProvider)
        .writeProfile(userId: profile.userId, profile: profile);
    if (_disposed) return;
    _pin(ref);
    if (state.valueOrNull != profile) state = AsyncData<ApiProfile?>(profile);
  }

  /// Refetches the profile, keeping what is already known if it fails.
  ///
  /// Returns the failure instead of throwing it, for the same reason as
  /// [BackendUserController.refresh]: pull-to-refresh over a dead connection
  /// should leave the profile on screen and say so, not replace it with an
  /// error page.
  Future<AppFailure?> refresh() async {
    final ApiUser? user = ref.read(backendUserProvider).valueOrNull;
    if (user == null) return const UnauthorizedFailure();
    return _refresh(user, _generation);
  }

  FutureOr<ApiProfile?> _load(ApiUser user, int generation) {
    if (_stale(generation)) throw const UnauthorizedFailure();

    final CachedProfile? cached = ref
        .read(profileCacheProvider)
        .readProfile(user.id);
    if (cached == null) return _fetch(user, generation);

    _pin(ref);
    unawaited(_refresh(user, generation));
    return cached.profile;
  }

  Future<AppFailure?> _refresh(ApiUser user, int generation) async {
    try {
      final ApiProfile? profile = await _fetch(user, generation);
      if (_stale(generation)) return null;
      // See [BackendUserController.refresh]: an unchanged profile must not
      // rebuild the screens watching it.
      if (!state.hasValue || state.valueOrNull != profile) {
        state = AsyncData<ApiProfile?>(profile);
      }
      return null;
    } on AppFailure catch (failure) {
      return failure;
    }
  }

  /// One round trip, throwing on failure.
  Future<ApiProfile?> _fetch(ApiUser user, int generation) async {
    final Result<ApiProfile> result = await ref
        .read(accountApiProvider)
        .profile(user.id);

    final ApiProfile? profile = switch (result) {
      Ok<ApiProfile>(:final ApiProfile value) => value,
      // A 404 is an answer, not a failure — this account has no profile yet —
      // so it is cached like any other, or a driver who never filled one in
      // pays for the round trip on every launch to be told the same thing.
      Err<ApiProfile>(failure: NotFoundFailure()) => null,
      Err<ApiProfile>(:final AppFailure failure) => throw failure,
    };

    if (_stale(generation)) return profile;
    await ref
        .read(profileCacheProvider)
        .writeProfile(userId: user.id, profile: profile);
    if (!_stale(generation)) _pin(ref);
    return profile;
  }
}

final AutoDisposeAsyncNotifierProvider<ProfileController, ApiProfile?>
profileProvider =
    AutoDisposeAsyncNotifierProvider<ProfileController, ApiProfile?>(
      ProfileController.new,
      name: 'profile',
    );

/// Whose initials stand in for a missing photo, wherever the signed-in driver's
/// avatar appears.
///
/// One rule for every screen, so moving between them never changes the letters.
/// The auth provider's own name is left out: it can be an empty string.
final AutoDisposeProvider<String?> avatarLabelProvider =
    Provider.autoDispose<String?>((Ref ref) {
      final ApiProfile? profile = ref.watch(profileProvider).valueOrNull;
      return profile?.displayName ?? ref.watch(currentUserProvider)?.email;
    }, name: 'avatarLabel');

/// Where the driver's photo is on this device, or null when they have none.
///
/// Follows [profileProvider], and downloads the photo when the profile names
/// one this device has no copy of: a new sign-in, or a photo changed on
/// another phone.
final AutoDisposeFutureProvider<String?> localProfilePhotoProvider =
    FutureProvider.autoDispose<String?>((Ref ref) async {
      final (String userId, String? url)? photo = ref.watch(
        profileProvider.select((AsyncValue<ApiProfile?> value) {
          final ApiProfile? profile = value.valueOrNull;
          return profile == null
              ? null
              : (profile.userId, profile.profilePhotoUrl);
        }),
      );
      if (photo == null) return null;
      final (String userId, String? url) = photo;
      if (url == null) return null;

      final ProfilePhotoStore store = ref.watch(profilePhotoStoreProvider);
      final AccountApi api = ref.watch(accountApiProvider);
      final KeepAliveLink link = ref.keepAlive();
      try {
        final String? cached = await store.cached(url);
        if (cached != null) return cached;

        final Result<Uint8List> image = await api.profilePhoto(userId);
        final Result<String> saved = switch (image) {
          Ok<Uint8List>(:final Uint8List value) => await store.save(
            value,
            url: url,
          ),
          Err<Uint8List>(:final AppFailure failure) => throw failure,
        };
        return switch (saved) {
          Ok<String>(:final String value) => value,
          Err<String>(:final AppFailure failure) => throw failure,
        };
      } on Object {
        // Only successes stay, for the reason given on [_pin].
        link.close();
        rethrow;
      }
    }, name: 'localProfilePhoto');

/// Spaces pulls on the profile screen, which ask for the profile and the
/// totals each time.
///
/// Outlives the screen, so leaving and coming back doesn't start it over.
final Provider<ManualRefreshThrottle> profileRefreshThrottleProvider =
    Provider<ManualRefreshThrottle>((Ref ref) {
      ref.watch(currentUserProvider.select((AuthUser? user) => user?.id));
      return ManualRefreshThrottle();
    }, name: 'profileRefreshThrottle');
