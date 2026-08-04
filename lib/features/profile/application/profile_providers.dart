import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/media/profile_photo_store.dart';

/// The backend record for the signed-in identity.
///
/// Refetches when the signed-in identity changes, so signing out clears it and
/// signing in as someone else reloads. The [AppFailure] is rethrown so the UI
/// can render it through `AsyncValue.error` and describe it with the localized
/// message.
final AutoDisposeFutureProvider<ApiUser> backendUserProvider =
    FutureProvider.autoDispose<ApiUser>((Ref ref) async {
      // `currentUserProvider`, not `authStateProvider`: the latter starts as
      // AsyncLoading and then flips to AsyncData, which would rebuild this and
      // fire a second identical request on every launch. The former reports the
      // service's cached user during that window, so the value is stable and
      // only a genuinely different account refetches.
      final AuthUser? user = ref.watch(currentUserProvider);
      if (user == null) throw const UnauthorizedFailure();

      final AccountApi api = ref.watch(accountApiProvider);
      final Result<ApiUser> result = await api.currentUser();
      return switch (result) {
        Ok<ApiUser>(:final ApiUser value) => _pin(ref, value),
        Err<ApiUser>(:final AppFailure failure) => throw failure,
      };
    }, name: 'backendUser');

/// Holds [value] against auto-disposal and returns it.
///
/// The identity chain is watched almost entirely by the drawer, so without
/// this it is torn down the moment the drawer closes and rebuilt from nothing
/// the next time it opens — two round trips, during which the header has no
/// name and renders a fallback the driver then watches get replaced. Pinning
/// makes that happen at most once per signed-in session.
///
/// **Only successes are pinned.** A failure left cached would strand a driver
/// who opened the drawer with no signal on an error until they restarted the
/// app; letting it dispose means the next open simply tries again.
///
/// Pinning does not outlive the account: every provider here watches
/// [currentUserProvider], and a changed identity rebuilds them regardless of
/// the link.
T _pin<T>(Ref ref, T value) {
  ref.keepAlive();
  return value;
}

/// The signed-in user's profile, or **null when they haven't created one**.
///
/// A 404 from `GET /api/v1/profiles/{user_id}` is not an error here — it is the
/// normal state of a brand-new account, and the screen turns it into an
/// invitation to set one up. Every other failure still throws.
final AutoDisposeFutureProvider<ApiProfile?> profileProvider =
    FutureProvider.autoDispose<ApiProfile?>((Ref ref) async {
      final ApiUser user = await ref.watch(backendUserProvider.future);
      final AccountApi api = ref.watch(accountApiProvider);

      final Result<ApiProfile> result = await api.profile(user.id);
      return switch (result) {
        Ok<ApiProfile>(:final ApiProfile value) => _pin(ref, value),
        // A 404 is an answer, not a failure — this account has no profile yet
        // — so it is worth pinning too, or a new user pays for the round trip
        // on every drawer open to be told the same thing.
        Err<ApiProfile>(failure: NotFoundFailure()) => _pin(ref, null),
        Err<ApiProfile>(:final AppFailure failure) => throw failure,
      };
    }, name: 'profile');

/// The locally stored profile photo, if one was chosen on this device.
///
/// Separate from [profileProvider] because the two have different lifetimes:
/// the photo survives on disk while `profile_photo_url` stays empty, since the
/// API has nowhere to upload it to. See [ProfilePhotoStore].
final AutoDisposeFutureProvider<String?> localProfilePhotoProvider =
    FutureProvider.autoDispose<String?>((Ref ref) async {
      final ApiUser user = await ref.watch(backendUserProvider.future);
      final ProfilePhotoStore store = ref.watch(profilePhotoStoreProvider);
      return _pin(ref, await store.savedPath(userId: user.id));
    }, name: 'localProfilePhoto');
